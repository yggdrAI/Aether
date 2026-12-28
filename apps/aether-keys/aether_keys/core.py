"""What the window and the command line can ask for."""
import copy, json, os, re, threading, time, uuid
from pathlib import Path
from . import actions, apps, db, keys, names, presets, store
from .common import CONFIG, HOME, HYPR, Problem, now, run, short, which

lock = threading.RLock()
cache = {}


def refresh():
    with lock: cache.clear()


def dump():
    with lock:
        if "dump" not in cache: cache["dump"] = db.live()
        return cache["dump"]


def items(pid=None):
    """All shortcuts. Under another profile: only the desktop part differs."""
    with lock:
        s = store.read()
        if pid and pid != s["active"]: return db.desktop(dump(), store.profile(s, pid), s["texts"])
        if "items" not in cache:
            out = db.desktop(dump(), store.profile(s), s["texts"]) + db.system(dump())
            for a in store.apps_now():
                try: out += db.program(a, s["apps"].get(a.id, {}))
                except (Problem, OSError, ValueError, KeyError) as e: cache.setdefault("trouble", []).append(f"{a.name}: {e}")
            cache["items"] = db.index(out); cache["conflicts"] = db.conflicts(out)
        return cache["items"]


def by_id(i):
    e = next((e for e in items() if e["id"] == i), None)
    if not e: raise Problem("That shortcut is no longer there")
    return e


SHOW = ("id", "src", "app", "appName", "name", "desc", "icon", "cat", "group", "state", "on", "editable", "handler", "how", "file", "line", "problem", "opts", "caps", "say", "wasSay", "code", "time")


def view(_=None):
    """Everything the window shows."""
    es = items(); s = store.read(); c = cache["conflicts"]; d = dump()
    desk = [e for e in es if e["src"] != "app"]; hot = {i for x in c if x["kind"] == "clash" for i in x["ids"]}
    kinds = [x["kind"] for x in c]; week = now() - 7 * 86400
    slim = [{**{k: e[k] for k in SHOW}, "file": short(e["file"]) if e["file"] else "", "clash": e["id"] in hot, "do": e.get("do"), "keys": e["keys"], "command": e["act"]["cmd"] if e.get("act", {}).get("kind") == "exec" else None} for e in es]
    code, errs, _ = run("hyprctl", "configerrors", timeout=3)
    wrong = ["Hyprland reports a mistake in your configuration: " + short(l.strip())[:300] for l in errs.splitlines() if l.strip()][:3]
    return {"items": slim, "conflicts": c, "profile": {"id": s["active"], "title": store.profile(s)["title"]}, "cats": names.CATS,
            "stats": {"all": len(es), "editable": sum(e["editable"] for e in es), "same": kinds.count("same"), "clash": kinds.count("clash"), "broken": kinds.count("broken"), "recent": sum(e["time"] > week for e in es), "off": sum(not e["on"] for e in es), "custom": sum(e["state"] == "custom" for e in es),
                      "apps": sum(e["src"] == "app" for e in es), "desktop": len(desk)},
            "trouble": wrong + cache.get("trouble", []) + [x["text"] for x in d["problems"] if "id" not in x] + [f"{x['keys']} in {short(x['file'] or '?')}, line {x['line']}: Hyprland does not know this key" for x in d.get("broken") or []]}


def programs(_=None):
    items(); out = []
    e = names.desktop_entries(); s = store.read()
    for a in store.apps_now():
        n = [x for x in cache["items"] if x["app"] == a.id]
        out.append({"id": a.id, "name": a.name, "icon": (e.get(a.desktop) or {}).get("icon", ""), "count": len(n), "editable": a.editable, "source": a.source, "how": a.how, "link": getattr(a, "link", ""), "desktop": a.desktop, "changed": len(s["apps"].get(a.id, {}))})
    return {"apps": out, "silent": store.silent}


def sources(_=None):
    """Where shortcuts can come from on this computer, and what was found there."""
    d = dump(); es = items(); out = []
    add = lambda group, name, note, state="ok": out.append({"group": group, "name": name, "note": note, "state": state})
    files = {}
    for b in d["binds"]: files[b.get("file")] = files.get(b.get("file"), 0) + 1
    ver = run("hyprctl", "version")[1].split("\n")[0]
    add("Hyprland", re.sub(r"^(Hyprland \S+).*", r"\1", ver) or "Hyprland", f"{len(d['binds'])} shortcuts in use, {len(d.get('replaced') or [])} older definitions replaced by later files, {len(d.get('gestures') or [])} touchpad gestures")
    for f, n in files.items(): add("Hyprland", short(f or "unknown file"), f"{n} shortcut{'s' if n != 1 else ''}")
    live = len(json.loads(run("hyprctl", "-j", "binds")[1] or "[]")); extra = live - len(d["binds"]) - len(d["made"])
    if extra > 0: add("Hyprland", "Added while running", f"{extra} shortcuts were set by a program after login; Aether Keys can count them but not name them", "note")
    on = lambda u: run("systemctl", "--user", "is-active", u)[1].strip() == "active"
    has = lambda n: not run("pgrep", "-u", os.getuid(), "-x", n)[0]
    def owner(n):
        code, o, _ = run("busctl", "--user", "--json=short", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", n, timeout=3)
        try: return Path(f"/proc/{json.loads(o)['data'][0]}/comm").read_text().strip()
        except (ValueError, KeyError, OSError): return ""
    shell = on("aether-shell")
    add("Desktop", "Session", f"Wayland, {os.environ.get('XDG_CURRENT_DESKTOP', 'Hyprland')}")
    add("Desktop", "Bar, dock, launcher and control centre", "Aether shell, running. They open through the shortcuts above and have no other global ones" if shell else "The Aether shell is not running", "ok" if shell else "note")
    add("Desktop", "Notifications", owner("org.freedesktop.Notifications") or "Nothing shows notifications", "ok" if owner("org.freedesktop.Notifications") else "note")
    portal = owner("org.freedesktop.portal.Desktop")
    n = sum(e["id"].startswith("sys:portal") for e in es)
    add("Desktop", "Portals", ("Running. " if portal else "Not running. ") + (f"{n} shortcuts offered by applications" if n else "No application has asked for a global shortcut"), "ok" if portal else "note")
    add("Desktop", "KDE and GNOME shortcut services", "Not running, so shortcuts set in KDE or GNOME settings have no effect here" if not has("kglobalacceld") and not has("gsd-media-keys") else "Running", "note")
    add("Desktop", "Clipboard history", "cliphist" if which("cliphist") else "Not installed", "ok" if which("cliphist") else "note")
    add("Desktop", "Screenshots", ", ".join(x for x in ("grim", "slurp", "swash", "hyprpicker") if which(x)) or "No tools installed")
    rec = [x for x in ("wf-recorder", "wl-screenrec", "gpu-screen-recorder", "obs") if which(x)]
    add("Desktop", "Screen recording", ", ".join(rec) or "No recorder that works on Hyprland is installed, so there is no shortcut to offer", "ok" if rec else "note")
    for a in programs()["apps"]: add("Applications", a["name"], f"{a['count']} shortcuts. {a['source']}", "ok")
    return out


def look(p): return db.look(items(), p["keys"], p.get("id"))
def search(p): return db.search(items(), p["text"])


# ---- changing
def title(s, base):
    n, t = 2, base
    while any(p["title"] == t for p in s["profiles"].values()): t = f"{base} {n}"; n += 1
    return t


def writable(s):
    """Default stays as it is: the first change there goes on in Custom, or in a new profile if Custom is in use."""
    if s["active"] != "default": return store.profile(s)
    if not s["profiles"]["custom"]["set"] and not s["profiles"]["custom"]["add"]: s["active"] = "custom"
    else:
        s["active"] = "p" + uuid.uuid4().hex[:8]; s["profiles"][s["active"]] = {"title": title(s, "Custom"), "note": "Your own changes", "set": [], "add": []}
    return store.profile(s)


def entry_of(p, e):
    """The stored change of a shortcut from the configuration files; made when there is none yet."""
    c = next((c for c in p["set"] if c["id"] == e["id"]), None) or next((c for c in p["set"] if c["base"] == e.get("base") and c["mark"] == e.get("mark") and e["state"] in ("changed", "off")), None)
    if not c: c = {"id": e["id"], "base": e["base"], "mark": e["mark"], "name": e["name"]}; p["set"].append(c)
    c["time"] = now(); return c


def tidy(p): p["set"] = [c for c in p["set"] if c.get("off") or c.get("keys") or c.get("act") or "opts" in c]


def switch_off(s, p, e):
    if e["src"] == "app":
        a, st = app_state(s, e); st[e["slot"]] = {**stored(e), "to": None, "time": now()}
    elif e["state"] == "custom":
        x = next(a for a in p["add"] if a["id"] == e["id"]); x["off"] = True; x["time"] = now()
    else: entry_of(p, e)["off"] = True


def app_state(s, e): return next(a for a in store.apps_now() if a.id == e["app"]), s["apps"].setdefault(e["app"], {})


def stored(e):
    r = e["row"]
    return {"from": r["key"], "action": r["action"], "name": r["name"], **{k: r[k] for k in ("raw", "mode") if k in r}}


def claim(s, p, text, e, replace, back=False, share=False):
    """The new combination, if it is free or its owner may be replaced. Nothing is ever taken silently."""
    if isinstance(text, list): seq = text
    else: seq = [text]
    first = db.look(items(), seq[0], e["id"] if e else None)
    if not first["ok"]: raise Problem(first["errors"][0])
    if first["errors"]: raise Problem(first["errors"][0])
    combos = [keys.parse(t) for t in seq]
    if not all(combos): raise Problem("That is not a key combination")
    if len(combos) == 1:
        if back: first["clash"] = [x for x in first["clash"] if x["state"] != "original"] # going back next to one that was always there
        if share and e and e["src"] == "app": first["clash"] = [] # both stay; the app decides by where you are
        blocked = [x for x in first["clash"] if x["id"] not in (replace or [])]
        if blocked: raise Problem(f"{first['say']} is already used for: " + "; ".join(x["name"] for x in blocked), clash=first["clash"])
        for x in first["clash"]: switch_off(s, p, by_id(x["id"]))
    return combos


def reply(note): refresh(); return {"note": note, "view": view()}


def change(q):
    """Edit one shortcut: keys, name, description, category, options, action, on or off."""
    with store.alone():
        refresh(); e = by_id(q["id"]); s = store.read(); label = e["name"]
        if not e["editable"]: raise Problem(e["how"] or "This one cannot be changed from here")
        replace = q.get("replace")
        if e["src"] == "app":
            a, st = app_state(s, e); now_keys = st.get(e["slot"], {}).get("to", e["row"]["key"])
            if q.get("off") is True: st[e["slot"]] = {**stored(e), "to": None, "time": now()}; note = f"Turned off in {e['appName']}: {label}"
            elif q.get("off") is False and "keys" not in q:
                claim(s, None, e["row"]["key"], e, replace, True); st.pop(e["slot"], None); note = f"Turned on in {e['appName']}: {label}"
            else:
                ks = q["keys"] if isinstance(q["keys"], list) else [q["keys"]]
                for k in ks:
                    why = a.allowed(keys.parse(k) or "")
                    if why: raise Problem(why)
                    if (keys.parse(k) or "").split("+")[-1].startswith("mouse"): raise Problem(f"Mouse buttons cannot be set for {a.name} from here")
                combos = claim(s, None, ks, e, replace, share=bool(q.get("share")))
                if combos == e["row"]["key"]: st.pop(e["slot"], None)
                else: st[e["slot"]] = {**stored(e), "to": combos, "time": now()}
                note = f"{e['appName']}: {label} is now {', '.join(map(keys.say, combos))}"
            if not st: s["apps"].pop(e["app"], None)
            store.commit(s, note); return reply(note)
        p = writable(s); note = f"Changed: {label}"
        if e["state"] == "custom": x = next(a for a in p["add"] if a["id"] == e["id"]); x["time"] = now()
        elif e["state"] == "waiting" and q.get("off") is None: raise Problem("The original of this change is gone; it can only be removed")
        else: x = entry_of(p, e)
        if "keys" in q and q["keys"]:
            combo = claim(s, p, q["keys"], e, replace)[0]
            x.pop("off", None)
            if e["state"] != "custom" and combo == (e["was"] or e["keys"])[0][0] and not (e["state"] == "changed" and not e["was"]): x.pop("keys", None)
            else: x["keys"] = keys.hypr(combo)
            note = f"{label} is now {keys.say(combo)}"
        if q.get("off") is True: x["off"] = True; note = f"Turned off: {label}"
        elif q.get("off") is False and not q.get("keys"):
            if e["keys"]: claim(s, p, e["keys"][0][0], e, replace, True)
            x.pop("off", None); note = f"Turned on: {label}"
        if "opts" in q: x["opts"] = {k: True for k in db.OPTS if (q["opts"] or {}).get(k)}
        if q.get("do"):
            act, name, cat, w = actions.build(q["do"]["type"], q["do"]["params"])
            x["act"] = act; x["do"] = {"type": q["do"]["type"], "params": actions.clean(q["do"]["type"], q["do"]["params"])}
            if e["state"] == "custom": x["words"] = w; x["name"] = q.get("name") or name; x["cat"] = q.get("cat") or cat
            else: s["texts"].setdefault(x["id"], {}).setdefault("name", q.get("name") or name); x["name"] = name
        for k in ("name", "desc", "cat"):
            if k in q:
                v = str(q[k]).strip()[:200]
                if e["state"] == "custom":
                    if v or k == "desc": x[k] = v
                else:
                    t = s["texts"].setdefault(x["id"], {})
                    if v and v != e.get(k) or v and k in t: t[k] = v
                    elif not v: t.pop(k, None)
                    if not t: s["texts"].pop(x["id"], None)
        tidy(p); store.commit(s, note); return reply(note)


def restore(q):
    """Back to how the configuration file or the application has it."""
    with store.alone():
        refresh(); s = store.read(); e = by_id(q["id"])
        if e["src"] == "app":
            a, st = app_state(s, e)
            if e["slot"] not in st: raise Problem("It is already the original")
            claim(s, None, e["row"]["key"], e, q.get("replace"), True); st.pop(e["slot"])
            if not st: s["apps"].pop(e["app"], None)
        else:
            p = store.profile(s)
            if e["state"] == "custom": raise Problem("This is your own shortcut; there is no original")
            c = entry_of(p, e)
            if e["state"] != "waiting" and (e["was"] or e["state"] == "off"): claim(s, p, (e["was"] or e["keys"])[0][0], e, q.get("replace"), True)
            p["set"].remove(c); s["texts"].pop(c["id"], None)
        note = f"Back to the original: {e['name']}"
        store.commit(s, note); return reply(note)


def create(q):
    with store.alone():
        refresh(); s = store.read(); p = writable(s)
        act, name, cat, w = actions.build(q["do"]["type"], q["do"]["params"])
        combo = claim(s, p, q["keys"], None, q.get("replace"))[0] if q.get("keys") else None
        if not combo: raise Problem("Press the keys for the new shortcut")
        if q.get("force") is not True and act["kind"] == "exec" and q["do"]["type"] in ("command", "script"):
            bad = actions.inspect(q["do"]["params"].get("cmd", "") if q["do"]["type"] == "command" else act["cmd"])["errors"]
            if bad: raise Problem(bad[0], canForce=True)
        a = {"id": "c" + uuid.uuid4().hex[:8], "name": str(q.get("name") or name).strip()[:200], "desc": str(q.get("desc") or "").strip()[:300], "cat": q.get("cat") if q.get("cat") in names.CATS else cat, "words": w, "keys": keys.hypr(combo),
             "do": {"type": q["do"]["type"], "params": actions.clean(q["do"]["type"], q["do"]["params"])}, "act": act, "opts": {k: True for k in db.OPTS if (q.get("opts") or {}).get(k)}, "time": now()}
        p["add"].append(a); tidy(p)
        note = f"Created: {a['name']}, {keys.say(combo)}"
        store.commit(s, note); return {**reply(note), "id": a["id"]}


def duplicate(q):
    """A second combination for the same action."""
    with store.alone():
        refresh(); s = store.read(); e = by_id(q["id"])
        if e["src"] != "hypr" or e["act"]["kind"] == "code" and not (known := same_action(e)): raise Problem("This action is code inside your configuration file, so it can have other keys but not a second set")
        p = writable(s); combo = claim(s, p, q["keys"], e, q.get("replace"))[0]
        act = e["act"] if e["act"]["kind"] != "code" else known
        a = {"id": "c" + uuid.uuid4().hex[:8], "name": e["name"], "desc": e["desc"], "cat": e["cat"], "words": e["words"], "keys": keys.hypr(combo), "do": e.get("do") or {"type": "copy", "params": {}}, "act": act, "opts": e["opts"], "time": now()}
        p["add"].append(a); note = f"{e['name']} also works with {keys.say(combo)}"
        store.commit(s, note); return {**reply(note), "id": a["id"]}


def same_action(e):
    for pattern, act in ((r"AetherSnap\.menu", {"kind": "snapmenu"}), (r"AetherSnap\.undo", {"kind": "snapundo"}), (r"AetherSnap\.auto", {"kind": "free"}), (r"AetherSnap\.tile", {"kind": "tile"}), (r"AetherWindows\.hide", {"kind": "minimise"}), (r"AetherImmersive", {"kind": "immersive"}), (r"zoomfunction\(-", {"kind": "zoom", "by": -0.3}), (r"zoomfunction\(", {"kind": "zoom", "by": 0.3})):
        if re.search(pattern, e["code"]): return act
    m = re.search(r'AetherSnap\.step\("(\w)"\)', e["code"])
    return {"kind": "snap", "dir": m[1]} if m else None


def delete(q):
    """Only your own shortcuts can be deleted; the ones in your files can be turned off."""
    with store.alone():
        refresh(); s = store.read(); e = by_id(q["id"]); p = store.profile(s)
        if e["state"] == "custom": p["add"] = [a for a in p["add"] if a["id"] != e["id"]]
        elif e["state"] == "waiting": p["set"] = [c for c in p["set"] if c["id"] != e["id"]]
        else: raise Problem("This shortcut is in your configuration files. It can be turned off, not deleted.")
        note = f"Deleted: {e['name']}"; store.commit(s, note); return reply(note)


# ---- profiles
def profiles(_=None):
    s = store.read(); out = []
    for pid, p in s["profiles"].items():
        n = len(p["set"]) + len(p["add"])
        out.append({"id": pid, "title": p["title"], "note": p.get("note", ""), "builtin": bool(p.get("builtin")), "active": pid == s["active"], "changes": n, "template": bool(presets.TEMPLATE.get(pid)) and not n})
    return out


SWITCHER = {"kind": "exec", "cmd": "$HOME/.local/bin/aether-shell do switcher"}


def template(pid):
    """A built-in profile compared with the shortcuts of your files, item by item."""
    base = [e for e in items("default")]; full = items(); out = []
    s = store.read()
    if s["active"] == "default": base = [e for e in full if e["src"] == "hypr"]
    use = {}
    for e in base:
        if e["on"] and e["keys"] and not e["submap"]: use.setdefault(e["keys"][0][0], []).append(e)
    for n, t in enumerate(presets.TEMPLATE.get(pid, [])):
        have = use.get(t["keys"], []); row = {"n": n, "caps": keys.caps(t["keys"]), "say": keys.say(t["keys"]), "keys": t["keys"], "replaces": [{"id": e["id"], "name": e["name"]} for e in have], "note": ""}
        if t.get("off"):
            row |= {"name": t["name"], "state": "off" if have else "done", "pick": bool(have)}
            if not have: row["note"] = "Not in use"
        else:
            try:
                if t["type"] == "window-switcher": act, name = SWITCHER, "Switch between windows"
                else: act, name, _, _ = actions.build(t["type"], t["params"])
            except Problem as x: row |= {"name": t["name"] or t["type"], "state": "missing", "note": str(x) + " (not installed)", "pick": False}; out.append(row); continue
            row["name"] = t["name"] or name
            norm = lambda a: (names.command(a["cmd"])[0] if a["kind"] == "exec" else json.dumps(a, sort_keys=True))
            alike = [e for e in have if e["name"] == row["name"] or norm(e["act"]) == norm(act) or (same_action(e) or {}) == act or e["act"]["kind"] == "exec" and act["kind"] == "exec" and names.app_for(names.program(act["cmd"])[0] or "-") and names.app_for(names.program(act["cmd"])[0]) == names.app_for(names.program(e["act"]["cmd"])[0] or "-")]
            if alike and len(alike) == len(have): row |= {"state": "done", "note": "Works already", "pick": False}
            elif have: row |= {"state": "conflict", "pick": False, "note": "Now: " + "; ".join(e["name"] for e in have)}
            else: row |= {"state": "new", "pick": True}
        out.append(row)
    return out


def table(pid):
    """combination -> what it does, for comparing"""
    out = {}
    for e in items(pid):
        if e["src"] == "hypr" and e["on"] and e["keys"] and e["state"] != "waiting": out.setdefault((e["submap"], e["keys"][0][0]), []).append(e["name"])
    return {k: "; ".join(sorted(v)) for k, v in out.items()}


def compare(q):
    s = store.read(); active = s["active"]
    a, b = table(q["a"]), table(q["b"])
    rows = [{"caps": keys.caps(k[1]), "a": a.get(k, ""), "b": b.get(k, "")} for k in sorted({*a, *b}, key=lambda k: k[1]) if a.get(k) != b.get(k)]
    return {"rows": rows, "same": sum(a.get(k) == b.get(k) for k in a), "a": s["profiles"][q["a"]]["title"], "b": s["profiles"][q["b"]]["title"]}


def plan(q):
    """What switching to a profile would do. Nothing is changed."""
    s = store.read(); pid = q["id"]; p = store.profile(s, pid)
    if presets.TEMPLATE.get(pid) and not p["set"] and not p["add"]: return {"id": pid, "title": p["title"], "note": p.get("note", ""), "template": template(pid)}
    c = compare({"a": s["active"], "b": pid})
    runs = [a["act"]["cmd"] for a in [*p["add"], *p["set"]] if a.get("act", {}).get("kind") == "exec" and not a.get("off")]
    after = db.conflicts([e for e in items(pid) if e["src"] == "hypr"]) if pid != s["active"] else []
    return {"id": pid, "title": p["title"], "note": p.get("note", ""), "rows": c["rows"], "commands": runs if p.get("imported") else [], "conflicts": [x for x in after if x["kind"] == "clash"], "from": c["a"]}


def use(q):
    """Switches profile. For a built-in one, "pick" says which of its shortcuts you want."""
    with store.alone():
        refresh(); s = store.read(); pid = q["id"]
        if pid not in s["profiles"]: raise Problem("That profile is gone")
        p = s["profiles"][pid]
        if "pick" in q:
            rows = {r["n"]: r for r in template(pid)}; base = {e["id"]: e for e in items("default" if s["active"] != "default" else None)}
            p["set"], p["add"] = [], []
            for n in q["pick"]:
                r, t = rows[n], presets.TEMPLATE[pid][n]
                for x in r["replaces"]: c = entry_of(p, {**base[x["id"]], "state": "original"}); c["off"] = True
                if t.get("off"): continue
                if t["type"] == "window-switcher": act, name, cat, w, do = SWITCHER, "Switch between windows", "Window Management", "", {"type": "copy", "params": {}}
                else: act, name, cat, w = actions.build(t["type"], t["params"]); do = {"type": t["type"], "params": actions.clean(t["type"], t["params"])}
                p["add"].append({"id": "c" + uuid.uuid4().hex[:8], "name": t["name"] or name, "desc": "", "cat": cat, "words": w, "keys": keys.hypr(t["keys"]), "do": do, "act": act, "opts": {}, "time": now()})
        s["active"] = pid; p.pop("imported", None)
        note = f"Switched to the profile {p['title']}"
        store.commit(s, note, "profile"); return reply(note)


def profile_new(q):
    with store.alone():
        s = store.read(); src = s["profiles"][q.get("from") or s["active"]]; pid = "p" + uuid.uuid4().hex[:8]
        s["profiles"][pid] = {"title": title(s, (q.get("title") or src["title"]).strip()[:60] or "Profile"), "note": (q.get("note") or "").strip()[:200], "set": copy.deepcopy(src["set"]), "add": copy.deepcopy(src["add"])}
        store.commit(s, f"New profile: {s['profiles'][pid]['title']}", "profile"); refresh(); return pid


def profile_edit(q):
    with store.alone():
        s = store.read(); p = s["profiles"][q["id"]]
        if q.get("reset"):
            if q["id"] == s["active"]: raise Problem("Switch to another profile first")
            note = f"Emptied the profile {p['title']}"; p["set"], p["add"] = [], []
        elif q.get("delete"):
            if q["id"] == s["active"]: raise Problem("Switch to another profile first")
            if p.get("builtin"): raise Problem("This one comes with Aether Keys; it can be emptied, not deleted")
            note = f"Deleted the profile {p['title']}"; del s["profiles"][q["id"]]
        else:
            if p.get("builtin"): raise Problem("This one comes with Aether Keys; duplicate it to give it a name of your own")
            t = (q.get("title") or "").strip()[:60]
            if t and t != p["title"]: p["title"] = title(s, t)
            note = f"Renamed a profile to {p['title']}"
        store.commit(s, note, "profile"); refresh(); return profiles()


def export(q):
    s = store.read(); p = s["profiles"][q.get("id") or s["active"]]
    path = Path(os.path.expanduser(q.get("path") or "")).absolute() if q.get("path") else (HOME / "Documents" if (HOME / "Documents").is_dir() else HOME) / ("aether-keys-" + re.sub(r"\W+", "-", p["title"].lower()).strip("-") + ".json")
    if path.exists() and not q.get("replace"): raise Problem(f"{short(path)} exists already", exists=str(path))
    data = {"aether-keys": 1, "title": p["title"], "note": p.get("note", ""), "set": p["set"], "add": p["add"], "texts": {k: v for k, v in s["texts"].items() if any(c["id"] == k for c in p["set"])}}
    if not path.parent.is_dir(): raise Problem(f"The folder {short(path.parent)} does not exist")
    path.write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n")
    return {"path": short(path), "count": len(p["set"]) + len(p["add"])}


def import_(q):
    """Reads a profile file into a new profile. It is not switched on, and nothing in it is run."""
    path = Path(os.path.expanduser(q["path"].removeprefix("file://")))
    try:
        if path.stat().st_size > 2_000_000: raise Problem("That file is too large for a Aether Keys profile")
        d = json.loads(path.read_text())
    except (OSError, ValueError): raise Problem("That file is not a Aether Keys profile")
    if not isinstance(d, dict) or d.get("aether-keys") != 1 or not isinstance(d.get("set"), list) or not isinstance(d.get("add"), list): raise Problem("That file is not a Aether Keys profile")
    def act(a):
        if a is None: return None
        if not isinstance(a, dict) or a.get("kind") not in store.SAFE: raise Problem("The file contains an action Aether Keys does not know")
        ok = {"kind": a["kind"]}
        if a["kind"] == "exec": ok["cmd"] = str(a["cmd"])[:4000]; ok |= {"rules": {k: v for k, v in a["rules"].items() if k in ("workspace", "float") and isinstance(v, (str, bool, int))}} if isinstance(a.get("rules"), dict) else {}
        elif a["kind"] == "dsp":
            if not re.fullmatch(r"[a-z_]+(\.[a-z_]+)?", str(a.get("name"))): raise Problem("The file contains an action Aether Keys does not know")
            ok["name"] = a["name"]
            if "arg" in a:
                if not isinstance(a["arg"], (str, int, float, bool)) and not (isinstance(a["arg"], dict) and all(isinstance(v, (str, int, float, bool)) for v in a["arg"].values())): raise Problem("The file contains an action Aether Keys does not know")
                ok["arg"] = a["arg"]
        elif a["kind"] == "snap": ok["dir"] = str(a.get("dir"))[:1]
        elif a["kind"] == "zoom": ok["by"] = float(a.get("by", 0.3))
        return ok
    def combo(k):
        c = keys.parse(k or "")
        if not c: raise Problem(f"The file contains a key combination that does not exist here: {str(k)[:60]}")
        return keys.hypr(c)
    try:
        sets = [{k: v for k, v in {"id": str(c["id"]), "base": str(c["base"]), "mark": str(c["mark"]), "name": str(c.get("name", ""))[:200], "off": bool(c.get("off")) or None, "keys": combo(c["keys"]) if c.get("keys") else None, "act": act(c.get("act")), "opts": {o: True for o in db.OPTS if c["opts"].get(o)} if isinstance(c.get("opts"), dict) else None, "time": now()}.items() if v is not None} for c in d["set"]]
        adds = [{"id": "c" + uuid.uuid4().hex[:8], "name": str(a["name"])[:200], "desc": str(a.get("desc", ""))[:300], "cat": a.get("cat") if a.get("cat") in names.CATS else "Custom", "words": str(a.get("words", ""))[:200], "keys": combo(a["keys"]), "act": act(a["act"]), "do": tidy_do(a.get("do")), "opts": {o: True for o in db.OPTS if (a.get("opts") or {}).get(o)}, "off": bool(a.get("off")), "time": now()} for a in d["add"]]
    except (KeyError, TypeError, ValueError, AttributeError): raise Problem("The file is damaged or was made by something else")
    with store.alone():
        s = store.read(); pid = "p" + uuid.uuid4().hex[:8]
        s["profiles"][pid] = {"title": title(s, str(d.get("title") or "Imported")[:60]), "note": str(d.get("note", ""))[:200], "set": sets, "add": adds, "imported": True}
        store.commit(s, f"Imported the profile {s['profiles'][pid]['title']}", "profile"); refresh(); return pid


def tidy_do(d):
    try: return {"type": d["type"], "params": actions.clean(d["type"], d["params"])}
    except (Problem, TypeError, KeyError): return {"type": "copy", "params": {}}


# ---- history and backups
def history(_=None): return [{k: h[k] for k in ("id", "t", "kind", "note", "profile")} for h in store.history()]


def undo(q=None):
    """Back to how everything was before one change, including the changes after it."""
    with store.alone():
        h = store.history()
        if not h: raise Problem("There is nothing to undo")
        n = next((i for i, x in enumerate(h) if x["id"] == q["id"]), None) if q and q.get("id") else 0
        if n is None: raise Problem("That change is no longer in the history")
        s = h[n]["before"]; note = ("Undid: " + h[n]["note"]) if n == 0 else f"Undid {n + 1} changes, back to before: {h[n]['note']}"
        store.commit(s, note, "undo"); return reply(note)


def backups(_=None): return [{"id": b["id"], "t": b["t"], "note": b["note"], "auto": b["auto"], "count": len(b["files"])} for b in store.backups()]
def backup(q=None):
    i = store.make_backup((q or {}).get("note") or "Made by you"); return {"id": i, "list": backups()}
def backup_look(q): return store.backup_diff(q["id"])
def backup_restore(q):
    with store.alone(): store.restore_backup(q["id"], q["files"])
    time.sleep(.6); return reply("Restored")


def test_run(q):
    """Runs a command once, because you pressed the button for it."""
    act, *_ = actions.build(q["type"], q["params"])
    if act["kind"] != "exec": raise Problem("Only commands can be tried from here")
    bad = actions.inspect(act["cmd"])["errors"]
    if bad: raise Problem(bad[0])
    rules = f", {store.lua(act['rules'])}" if act.get("rules") else ""
    code, out, _ = run("hyprctl", "dispatch", f"hl.dsp.exec_cmd({store.lua(act['cmd'])}{rules})")
    if not out.strip().startswith("ok"): raise Problem("Hyprland answered: " + out.strip()[:200])
    return "Started"


def inspect(q):
    try: act, name, cat, _ = actions.build(q["type"], q["params"])
    except Problem as e: return {"errors": [str(e)], "warnings": [], "final": "", "name": "", "cat": ""}
    r = actions.inspect(q["params"].get("cmd", "") if q["type"] == "command" else act["cmd"], bool(q["params"].get("terminal"))) if act["kind"] == "exec" else {"errors": [], "warnings": [], "program": "", "path": ""}
    rules = act.get("rules") or {}
    return {**r, "path": short(r["path"]), "final": db.written(act), "name": name, "cat": cat, "place": ", ".join([f"on workspace {rules.get('workspace')}"] * ("workspace" in rules) + ["floating"] * ("float" in rules)), "exec": act["kind"] == "exec"}


METHODS = {"view": view, "programs": programs, "sources": sources, "look": look, "search": search, "change": change, "restore": restore, "create": create, "duplicate": duplicate, "delete": delete, "profiles": profiles, "plan": plan, "use": use, "compare": compare, "profile.new": profile_new, "profile.edit": profile_edit,
           "export": export, "import": import_, "history": history, "undo": undo, "backups": backups, "backup": backup, "backup.look": backup_look, "backup.restore": backup_restore, "catalog": lambda _: actions.catalog(), "inspect": inspect, "test": test_run, "layout": lambda _: keys.layout(), "refresh": lambda _: (refresh(), view())[1]}
