"""The list of all shortcuts, put together from Hyprland, the system and the applications; conflicts and search."""
import json, os, re, time
from . import actions, apps, keys, names
from .common import HYPR, RUNTIME, Problem, run, short, which


def live():
    """What the running Hyprland has: from config/aether-keys.lua, plus its own list for shortcuts added later."""
    f = RUNTIME / f"aether-keys-{os.getpid()}.json"
    code, out, err = run("hyprctl", "eval", f'if not Aether Keys then error("absent", 0) end Aether Keys.dump("{f}")', timeout=5)
    if not out.strip().startswith("ok"):
        f.unlink(missing_ok=True)
        if "absent" in out: raise Problem("Hyprland is running without Aether Keys's part of the configuration. Run: hyprctl reload", absent=True)
        raise Problem("Hyprland does not answer: " + (out.strip() or err.strip() or "is it running?")[:200], absent=True)
    d = json.loads(f.read_text()); f.unlink()
    return d


def act_of(b):
    """An entry of the dump in the form your own shortcuts have, so it can be shown and edited."""
    what, args = b["what"][0], b["what"][1] if len(b["what"]) > 1 else []
    if what == "exec_cmd" and args: return {"kind": "exec", "cmd": args[0], **({"rules": args[1]} if len(args) > 1 and isinstance(args[1], dict) and args[1] else {})}
    if what == "function": return {"kind": "code"}
    return {"kind": "dsp", "name": what, **({"arg": args[0]} if args else {})}


def told(act, file=None, line=None):
    if act["kind"] == "exec": return names.command(act["cmd"])
    if act["kind"] == "dsp": return (*names.action(act["name"], [act["arg"]] if "arg" in act else []), "")
    if act["kind"] == "code": n = names.code(file, line, ""); return n[0], n[1], n[2], ""
    return "Custom action", "Custom", "", ""


def written(act):
    """How the action looks, for people who want to know exactly."""
    lua = lambda v: "{ " + ", ".join(f"{k} = {lua(x)}" for k, x in v.items()) + " }" if isinstance(v, dict) else json.dumps(v)
    if act["kind"] == "exec": return act["cmd"]
    if act["kind"] == "dsp": return f"hl.dsp.{act['name']}({lua(act['arg']) if 'arg' in act else ''})"
    return {"snap": "AetherSnap.step", "snapmenu": "AetherSnap.menu", "snapundo": "AetherSnap.undo", "tile": "AetherSnap.tile", "free": "AetherSnap.auto", "immersive": "AetherImmersive.toggle", "minimise": "AetherWindows.hide", "desktop": "AetherWindows.minimise", "zoom": "cursor zoom"}.get(act["kind"], "")


def broken(act):
    if act["kind"] != "exec": return ""
    prog = actions.inspect(act["cmd"])
    if prog["errors"]: return prog["errors"][0]
    if prog["program"] == "noctalia" and run("pgrep", "-u", os.getuid(), "-x", "noctalia")[0]: return "It is for Noctalia, which is not running"
    return ""


def entry(**k):
    e = {"src": "hypr", "desc": "", "app": "", "appName": "Desktop", "icon": "", "cat": "Custom", "words": "", "state": "original", "on": True, "editable": True, "handler": "Hyprland", "file": "", "line": 0, "how": "", "problem": "", "opts": {}, "keys": [], "was": [], "time": 0, "group": "", "code": "", "submap": ""}
    e.update(k)
    e["caps"] = [[keys.caps(c) for c in alt] for alt in e["keys"]]; e["say"] = " or ".join(", ".join(keys.say(c) for c in alt) for alt in e["keys"])
    e["wasSay"] = " or ".join(", ".join(keys.say(c) for c in alt) for alt in e["was"])
    return e


OPTS = ("locked", "repeating", "release", "long_press", "non_consuming", "ignore_mods", "dont_inhibit", "transparent")


def desktop(dump, profile, texts=None):
    """Hyprland's shortcuts as they are under a profile. Works for profiles that are not switched on, too."""
    out, change = [], {}
    pool = {c["id"]: c for c in profile.get("set", [])}
    for b in dump["binds"]: # same rule as find() in aether-keys.lua
        c = pool.get(b["id"])
        if c and c["mark"] == b["mark"] and c["base"] == b["base"]: change[b["id"]] = c; pool.pop(b["id"])
    for b in dump["binds"]:
        if b["id"] in change: continue
        c = next((c for c in pool.values() if c["base"] == b["base"] and c["mark"] == b["mark"]), None)
        if c: change[b["id"]] = c; pool.pop(c["id"])
    for b in dump["binds"]:
        c = change.get(b["id"]); first = keys.from_mask(b.get("mods"), b.get("key") or "", b.get("code"))
        act = act_of(b); name, cat, w, icon = told(act, b.get("file"), b.get("line"))
        opts = {k: True for k in OPTS if (b["opts"] or {}).get(k)} if isinstance(b["opts"], dict) else {}
        if isinstance(b["opts"], dict) and (b["opts"].get("description") or b["opts"].get("desc")): name = b["opts"].get("description") or b["opts"].get("desc")
        original = name
        if c and c.get("act"): act = c["act"]; name, cat, w, icon = told(act)
        t = (texts or {}).get(c["id"] if c else b["id"], {})
        combo = keys.parse(c["keys"]) if c and c.get("keys") else first
        out.append(entry(id=b["id"], name=t.get("name") or name, desc=t.get("desc", ""), cat=t.get("cat") or cat, words=w + " " + (original if t.get("name") else ""), icon=icon, keys=[[combo]] if combo else [], was=[[first]] if c and combo != first else [], on=not (c and c.get("off")),
                         state="off" if c and c.get("off") else "changed" if c else "original", opts={k: True for k in OPTS if c["opts"].get(k)} if c and "opts" in c else opts, act=act, code=written(act) if act["kind"] != "code" else names.code(b.get("file"), b.get("line"), "")[3],
                         submap=b.get("submap") or "", file=b.get("file") or "", line=b.get("line") or 0, base=b["base"], mark=b["mark"], time=(c or {}).get("time", 0)))
    for c in pool.values():
        out.append(entry(id=c["id"], name=c.get("name", "A changed shortcut"), cat="Custom", on=False, state="waiting", keys=[[keys.parse(c["keys"])]] if c.get("keys") else [], base=c["base"], mark=c["mark"], act={"kind": "code"}, code="", problem="The original is no longer in your configuration. The change comes back if it does.", time=c.get("time", 0)))
    for a in profile.get("add", []):
        combo = keys.parse(a["keys"]) if a.get("keys") else None
        icon = told(a["act"])[3] if a["act"]["kind"] == "exec" else ""
        if a["do"]["type"] == "app": icon = (names.desktop_entries().get(a["do"]["params"].get("id", "")) or {}).get("icon", "")
        out.append(entry(id=a["id"], name=a["name"], desc=a.get("desc", ""), cat=a.get("cat") or "Custom", words=a.get("words", ""), icon=icon, keys=[[combo]] if combo else [], on=not a.get("off") and bool(combo), state="custom", opts=a.get("opts") or {}, act=a["act"], do=a["do"], code=written(a["act"]), submap="", time=a.get("time", 0), handler="Hyprland, set by Aether Keys"))
    for e in out:
        if e["state"] == "waiting" or not e["on"]: continue
        e["problem"] = broken(e["act"])
        if not e["problem"] and e["keys"] and not all(keys.pressable(c) for c in e["keys"][0]): e["problem"] = f"No key on your keyboard types {keys.label(keys.split(e['keys'][0][0])[1])} by itself, so this never fires"
    return out


def system(dump):
    """Keys that are not Hyprland shortcuts but do something. For looking at, and for conflicts."""
    out = []
    one = lambda i, name, ks, how, cat="System", handler="System", words="", caps=None: out.append(entry(id="sys:" + i, src="system", appName="System", name=name, cat=cat, editable=False, handler=handler, how=how, words=words, keys=ks))
    code, text, _ = run("busctl", "--json=short", "get-property", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "HandlePowerKey", "HandlePowerKeyLongPress", timeout=3)
    did = [json.loads(l)["data"] for l in text.splitlines()] if not code else []
    say = {"poweroff": "Shut down", "suspend": "Suspend", "hibernate": "Hibernate", "reboot": "Restart", "lock": "Lock the screen"}
    if did and did[0] in say: one("power", say[did[0]], [["xf86poweroff"]], "Set by HandlePowerKey in /etc/systemd/logind.conf, a system file", handler="systemd-logind", words="power button")
    one("vt", "Switch to a text console", [[f"ctrl+alt+f{n}"] for n in range(1, 7)], "Built into Hyprland; it always works, also when the desktop hangs", handler="Hyprland, built in", words="tty virtual terminal")
    try: rq = int(open("/proc/sys/kernel/sysrq").read())
    except OSError: rq = 0
    if rq: one("sysrq", "Emergency keys of the kernel", [["alt+print"]], "Held together with a letter, for example B restarts at once. Set by kernel.sysrq", handler="Linux kernel", words="magic sysrq")
    for i, g in enumerate(dump.get("gestures") or []):
        a = g.get("action"); what = {"workspace": "Switch workspaces", "float": "Float the window", "close": "Close the window", "fullscreen": "Fullscreen"}.get(a) if isinstance(a, str) and not a.startswith("<") else None
        if not what:
            m = re.search(r"AetherWindows\.(\w+)", _line(g)); what = {"volume": "Change the volume", "down": "Minimise all windows", "up": "Bring back the last used window"}.get(m[1] if m else "", "Custom action")
        e = entry(id=f"sys:gesture{i}", src="system", appName="Touchpad", name=what, cat="Navigation", editable=False, handler="Hyprland gesture", file=g.get("file") or "", line=g.get("line") or 0, words="touchpad gesture swipe fingers", how="A touchpad gesture, set in the file shown")
        e["caps"] = [[[f"{g.get('fingers')} fingers", {"horizontal": "← →", "vertical": "↑ ↓", "left": "←", "right": "→", "up": "↑", "down": "↓"}.get(g.get("direction"), str(g.get("direction")))]]]; e["say"] = " ".join(e["caps"][0][0]); out.append(e)
    code, text, _ = run("hyprctl", "-j", "globalshortcuts", timeout=3)
    try: portal = json.loads(text or "[]")
    except ValueError: portal = []
    for i, g in enumerate(portal): out.append(entry(id=f"sys:portal{i}", src="system", appName="Global shortcuts", name=g.get("description") or g.get("name", "?"), cat="Applications", editable=False, handler="XDG desktop portal", how="An application offers this. Give it keys with a custom shortcut."))
    return out


def _line(g):
    import linecache
    return linecache.getline(g.get("file") or "", g.get("line") or 0)


def program(app, state):
    """One application's shortcuts, with your changes."""
    out = []
    rows = app.base(state)
    count = {}
    for r in rows:
        s = app.slot(r); count[s] = count.get(s, 0) + 1
        i = f"app:{app.id}:{s}" + (f"#{count[s]}" if count[s] > 1 else "")
        c = state.get(s) if count[s] == 1 else None
        to = c["to"] if c else r["key"]
        icon = (names.desktop_entries().get(app.desktop) or {}).get("icon", "")
        out.append(entry(id=i, src="app", app=app.id, appName=app.name, icon=icon, name=r["name"], desc=r.get("note", ""), group=r.get("group", ""), cat={"code": "Development", "org.gnome.Meld": "Development", "org.kde.dolphin": "File Management"}.get(app.id, "Applications"), keys=[to] if to else [r["key"]], was=[r["key"]] if c and to else [], on=not c or bool(to),
                         state="original" if not c else "changed" if to else "off", editable=app.editable and count[s] == 1, handler=app.name, how=app.how, code=r["action"], slot=s, row=r, time=(c or {}).get("time", 0)))
    return out


def outputs():
    """Next sound output."""
    code, text, _ = run("pactl", "-f", "json", "list", "sinks", timeout=4)
    sinks = [s["name"] for s in json.loads(text or "[]")] if not code else []
    names_ = {s["name"]: s.get("description", s["name"]) for s in json.loads(text or "[]")} if not code else {}
    if not sinks: raise Problem("No sound output found")
    cur = run("pactl", "get-default-sink")[1].strip()
    new = sinks[(sinks.index(cur) + 1) % len(sinks)] if cur in sinks else sinks[0]
    run("pactl", "set-default-sink", new)
    return names_[new]


# ---- conflicts
def conflicts(items):
    """Everything worth looking at. "clash" needs a decision; the others are good to know."""
    out, by = [], {}
    desk = [e for e in items if e["src"] == "hypr" and e["on"] and e["keys"] and e["state"] != "waiting"]
    sysk = {alt[0]: e for e in items if e["src"] == "system" for alt in e["keys"]}
    for e in desk: by.setdefault((e["submap"], e["keys"][0][0]), []).append(e)
    say = keys.say
    for (sub, combo), es in by.items():
        press = [e for e in es if not e["opts"].get("release") and not e["opts"].get("long_press")]
        if len(press) > 1: out.append({"kind": "clash", "combo": combo, "title": f"{say(combo)} does {len(press)} things", "text": "All of them happen when you press it: " + "; ".join(e["name"] for e in press), "ids": [e["id"] for e in press]})
        elif len(es) > 1: out.append({"kind": "note", "combo": combo, "title": f"{say(combo)} depends on how long you press", "text": "; ".join(e["name"] for e in es), "ids": [e["id"] for e in es]})
        if combo in sysk: out.append({"kind": "clash", "combo": combo, "title": f"{say(combo)} belongs to the system", "text": f"{sysk[combo]['name']} ({sysk[combo]['handler']}) uses it too", "ids": [e["id"] for e in es] + [sysk[combo]["id"]]})
        mods, key = keys.split(combo)
        if len(key) == 1 and not set(mods) - {"shift"}: out.append({"kind": "clash", "combo": combo, "title": f"{say(combo)} blocks typing", "text": "Without Super, Ctrl or Alt you can no longer type this character", "ids": [e["id"] for e in es]})
    for e in items:
        if e["src"] == "hypr" and e["problem"]: out.append({"kind": "waiting" if e["state"] == "waiting" else "broken", "combo": e["keys"][0][0] if e["keys"] else "", "title": f"{e['say'] or 'A change'}: {e['name']}", "text": e["problem"], "ids": [e["id"]]})
    loose = [(e, set(keys.split(e["keys"][0][0])[0]), keys.split(e["keys"][0][0])[1]) for e in desk if e["opts"].get("ignore_mods")]
    for e, mods, key in loose:
        for o in desk:
            if o is not e and keys.split(o["keys"][0][0])[1] == key and set(keys.split(o["keys"][0][0])[0]) > mods: out.append({"kind": "clash", "combo": o["keys"][0][0], "title": f"{o['say']} also triggers {e['say']}", "text": f"{e['name']} ignores extra modifier keys", "ids": [e["id"], o["id"]]})
    taken = {}
    global_ = {c[1]: es[0] for c, es in by.items() if not c[0]}
    for e in items:
        if e["src"] != "app" or not e["on"] or not e["keys"]: continue
        for alt in e["keys"]:
            for c in alt[:1]:
                if c in global_ and not global_[c]["opts"].get("non_consuming"): taken.setdefault((e["appName"], c), []).append(e)
    for (app, c), es in taken.items(): out.append({"kind": "taken", "combo": c, "title": f"{say(c)} never reaches {app}", "text": f"The desktop takes it for: {global_[c]['name']}. In {app} it would be: " + "; ".join(dict.fromkeys(e["name"] for e in es)), "ids": [global_[c]["id"]] + [e["id"] for e in es]})
    for app in {e["app"] for e in items if e["src"] == "app" and e["state"] != "original"}: # sequences that begin with a whole shortcut, and doubles you made
        mine = [e for e in items if e["app"] == app and e["on"] and e["keys"]]
        for e in mine:
            if e["state"] != "changed": continue
            for o in mine:
                a, b = e["keys"][0], o["keys"][0]
                if o is e: continue
                if a == b: out.append({"kind": "note", "combo": a[0], "title": f"{e['say']} has two uses in {e['appName']}", "text": f"{e['name']}; {o['name']}. Which one runs can depend on where you are in the app", "ids": [e["id"], o["id"]]})
                elif a == b[:len(a)] or b == a[:len(b)]: out.append({"kind": "note", "combo": a[0], "title": f"{e['say']} and {o['say']} overlap in {e['appName']}", "text": "One is the beginning of the other, so the app may wait for more keys", "ids": [e["id"], o["id"]]})
    same = {}
    for e in desk:
        if e["act"]["kind"] != "code": same.setdefault(json.dumps(e["act"], sort_keys=True) + e["submap"], []).append(e)
    for es in same.values():
        if len(es) > 1: out.append({"kind": "same", "combo": es[0]["keys"][0][0], "title": es[0]["name"], "text": "Works with " + ", ".join(dict.fromkeys(e["say"] for e in es)), "ids": [e["id"] for e in es]})
    rank = {"clash": 0, "broken": 1, "waiting": 2, "note": 3, "taken": 4, "same": 5}
    return sorted(out, key=lambda c: rank[c["kind"]])


def look(items, text, own=None):
    """Who has this combination, and is it a good one?"""
    combo = keys.parse(text)
    if not combo: return {"ok": False, "say": str(text), "errors": ["That is not a key combination"]}
    mods, key = keys.split(combo)
    mine = next((e for e in items if e["id"] == own), None)
    app = mine["app"] if mine and mine["src"] == "app" else ""
    using = [e for e in items if e["id"] != own and e["on"] and any(alt[0] == combo for alt in e["keys"])]
    slim = lambda e: {k: e[k] for k in ("id", "name", "src", "appName", "handler", "cat", "say", "code", "file", "line", "editable", "state", "problem")}
    r = {"ok": True, "combo": combo, "caps": keys.caps(combo), "say": keys.say(combo), "keys": keys.hypr(combo), "errors": [], "warnings": [],
         "desktop": [slim(e) for e in using if e["src"] == "hypr" and not e.get("submap")], "system": [slim(e) for e in using if e["src"] == "system"], "apps": [slim(e) for e in using if e["src"] == "app"]}
    r["clash"] = [e for e in (r["apps"] if app else r["desktop"]) if not app or next(x for x in items if x["id"] == e["id"])["app"] == app]
    if not keys.pressable(combo): r["errors"].append(f"No key on your keyboard types {keys.label(key)} by itself")
    if len(key) == 1 and not set(mods) - {"shift"}: r["errors"].append("Add Super, Ctrl or Alt, or you could no longer type this character")
    if key in ("return", "space", "tab", "backspace", "escape", "left", "right", "up", "down", "delete") and not set(mods) - {"shift"}: r["errors"].append(f"{keys.label(key)} is needed everywhere; add Super, Ctrl or Alt")
    if key in ("mouse:272", "mouse:273") and not mods: r["errors"].append("The mouse needs this button; add a modifier")
    if r["system"]: r["errors"].append(f"{r['say']} belongs to the system: {r['system'][0]['name']}")
    if app and r["desktop"]: r["warnings"].append(f"The desktop takes {r['say']} for {r['desktop'][0]['name']}, so the app would never see it")
    if not app and r["apps"]: r["warnings"].append("Applications would lose it: " + ", ".join(dict.fromkeys(f"{e['appName']} ({e['name']})" for e in r["apps"]))[:220])
    return r


# ---- search
STOP = set("a an the how do does i my me to for of in on is are what which shortcut shortcuts key keys keybinding keybindings hotkey hotkeys binding bindings press show all list find with can you please and or it that where want need use using this".split())
LIKE = [["open", "launch", "start", "opening", "run"], ["terminal", "console", "shell", "kitty"], ["window", "windows"], ["move", "send", "shift", "position"], ["switch", "go", "change", "focus", "next"], ["workspace", "workspaces", "desktop", "desktops"], ["screenshot", "aether-capture", "snip", "screenshots", "screengrab"],
        ["close", "quit", "exit", "kill"], ["file", "files", "folder", "dolphin", "explorer"], ["browser", "internet", "web", "firefox", "brave"], ["sound", "volume", "audio", "louder", "quieter"], ["lock", "locked"], ["wallpaper", "background"], ["fullscreen", "full"], ["maximise", "maximize", "bigger"], ["minimise", "minimize", "hide"],
        ["brightness", "brighter", "dimmer", "dim"], ["copy", "copied"], ["paste", "clipboard"], ["shutdown", "poweroff", "power", "off", "shut"], ["restart", "reboot"], ["notification", "notifications"], ["microphone", "mic"], ["music", "media", "track", "song", "play"], ["snap", "tile", "tiling", "layout", "layouts"], ["zoom", "magnify", "magnifier"],
        ["settings", "preferences"], ["search", "find"], ["app", "application", "applications", "apps", "program"], ["resize", "size", "larger", "smaller"], ["float", "floating"], ["sleep", "suspend"], ["emoji", "smiley"], ["logout", "log"], ["screen", "monitor", "display"]]
KIN = {w: i for i, g in enumerate(LIKE) for w in g}


def stem(w): return re.sub(r"(ing|ed|es|s)$", "", w) if len(w) > 4 else w
def split_words(t): return re.findall(r"[a-z0-9+#]+", t.lower())


def index(items):
    for e in items:
        name = split_words(e["name"]); e["_n"] = {stem(w) for w in name}
        e["_k"] = {KIN[w] for w in name if w in KIN}
        rest = split_words(" ".join([e["words"], e["cat"], e["appName"], e["desc"], e["group"]]))
        e["_r"] = {stem(w) for w in rest}; e["_rk"] = {KIN[w] for w in rest if w in KIN}
        e["_all"] = " ".join([e["name"], e["words"], e["cat"], e["appName"], e["say"], e["code"], e["desc"], e["say"].replace(" + ", " ")]).lower()
    return items


def search(items, text, limit=400):
    q = text.strip().lower().rstrip("?.! ")
    if not q: return [e["id"] for e in items]
    combo = keys.parse(re.sub(r"\s+", "+", re.sub(r"\s*\+\s*", "+", q))) if re.search(r"\+|\b(super|ctrl|alt|shift|win)\b", q) or re.fullmatch(r"f\d+|print", q) else None
    # word pairs that mean one thing
    q = q.replace("full screen", "fullscreen").replace("shut down", "shutdown").replace("log out", "logout").replace("screen shot", "screenshot").replace("notification center", "notification")
    ws = [w for w in split_words(q) if w not in STOP] or split_words(q)
    got = []
    for e in items:
        s = 0
        if combo:
            if any(combo in alt for alt in e["keys"]): s += 100
        hits = 0
        for w in ws:
            v = stem(w); kin = KIN.get(w)
            p = 10 if v in e["_n"] else 7 if kin is not None and kin in e["_k"] else 6 if len(w) > 2 and any(n.startswith(v) for n in e["_n"]) else 4 if v in e["_r"] else 3 if kin is not None and kin in e["_rk"] else 2 if len(w) > 1 and w in e["_all"] else 0
            s += p; hits += p > 0
        if combo and s < 100: continue
        if not combo and hits < len(ws) and not (len(ws) > 2 and hits >= len(ws) - 1): continue
        s = s / max(1, len(ws)) if not combo else s
        if e["src"] == "hypr": s += 2.5
        if e["on"]: s += .5
        s -= len(e["_n"]) * .15 # the plainer name first
        got.append((-s, e["name"], e["id"]))
    return [i for _, _, i in sorted(got)[:limit]]
