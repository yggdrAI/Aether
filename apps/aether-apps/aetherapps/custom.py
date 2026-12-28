"""Dock, launcher, shortcuts and visibility. The shell watches both files and redraws at once."""
import re, shutil
from pathlib import Path
from . import entries, icons
from .common import HOME, SHELL, USER_APPS, Problem, load, save, write

DOCK, LAUNCH = SHELL / "dock.json", SHELL / "launcher.json"
D0 = {"pinned": [], "items": {}, "folders": {}}
L0 = {"hidden": [], "unsearchable": [], "norecent": [], "favourites": [], "order": [], "groups": [], "folders": [], "recent": True}
def dock(): return {**D0, **load(DOCK, {})}
def launcher(): return {**L0, **load(LAUNCH, {})}
def _uid(prefix, taken):
    n = 1
    while f"{prefix}-{n}" in taken: n += 1
    return f"{prefix}-{n}"
def _text(s, what, most=60):
    s = " ".join(str(s).split())
    if not s or len(s) > most: raise Problem(f"{what} must have 1 to {most} characters")
    return s

# ---- dock
def dock_edit(op, id="", **a):
    d = dock(); p = d["pinned"]
    if op == "pin":
        entries.check_id(id)
        for f in d["folders"].values(): f["apps"] = [x for x in f["apps"] if x != id]
        if id not in p: p.insert(a.get("at", len(p)) if a.get("at", -1) >= 0 else len(p), id)
    elif op == "unpin":
        d["pinned"] = [x for x in p if x != id]
        for f in d["folders"].values(): f["apps"] = [x for x in f["apps"] if x != id]
        if id in d["folders"]:  # its apps go back to the dock, nothing is lost
            at = p.index(id) if id in p else len(p); d["pinned"][at:at] = d["folders"].pop(id)["apps"]
    elif op == "order":
        new = a["ids"]
        if sorted(new) != sorted(p): raise Problem("The dock changed meanwhile. Try again.")
        d["pinned"] = new
    elif op == "separator": p.insert(a.get("at", len(p)), _uid("separator", p))
    elif op == "folder":
        apps = [entries.check_id(x) for x in a.get("apps", [])]; new = _uid("folder", d["folders"])
        at = min([p.index(x) for x in apps if x in p] or [len(p)])
        d["pinned"] = [x for x in p if x not in apps]; d["pinned"].insert(min(at, len(d["pinned"])), new)
        d["folders"][new] = {"name": _text(a.get("name") or "Folder", "The name"), "icon": "", "apps": apps}
    elif op == "folder-apps":
        apps = [entries.check_id(x) for x in a["apps"]]; d["folders"][id]["apps"] = apps; d["pinned"] = [x for x in p if x not in apps]
    elif op == "item":  # look and behaviour of one icon: icon, label, args, open
        t = d["folders"][id] if id in d["folders"] else d["items"].setdefault(entries.check_id(id), {})
        for k, v in a["set"].items():
            if k not in ("icon", "label", "name", "args", "open"): raise Problem(f"Unknown dock setting {k}")
            if k == "icon" and v: v = icons.take(v) if v.startswith(("/", "file:")) else v
            if k == "args": t["argv"] = entries.split(v)
            if k == "open" and v not in ("", "focus", "new"): raise Problem("Unknown launch behaviour")
            if v: t[k] = v
            else: t.pop(k, None)
        if not t.get("args"): t.pop("argv", None)
        if id not in d["folders"] and not t: d["items"].pop(id)
    else: raise Problem(f"Unknown dock action {op}")
    save(DOCK, d); return d

# ---- launcher
def launcher_edit(op, id="", **a):
    l = launcher()
    if op == "list":  # favourites, hidden, unsearchable, norecent
        which = a["name"]
        if which not in ("favourites", "hidden", "unsearchable", "norecent"): raise Problem("Unknown list")
        entries.check_id(id); l[which] = [x for x in l[which] if x != id] + ([id] if a["on"] else [])
        if which == "hidden" and not a["on"]:  # an app its package hides needs saying so in its entry
            if entries.read(id)["fields"]["NoDisplay"] == "true": entries.change(id, {"NoDisplay": "false"})
    elif op == "order": l["order"] = [entries.check_id(x) if not x.startswith("folder-") else x for x in a["ids"]]
    elif op == "favourites": l["favourites"] = [entries.check_id(x) for x in a["ids"]]
    elif op == "recent": l["recent"] = bool(a["on"])
    elif op == "reset-order": l["order"] = []
    elif op in ("group", "folder"):  # new category or folder
        key = op + "s"; new = _uid(op, [g["id"] for g in l[key]])
        l[key].append({"id": new, "name": _text(a["name"], "The name"), "icon": a.get("icon") or "category", "apps": [entries.check_id(x) for x in a.get("apps", [])]})
        if op == "folder":
            for f in l[key][:-1]: f["apps"] = [x for x in f["apps"] if x not in l[key][-1]["apps"]]
    elif op == "edit":
        g = next((g for g in l["groups"] + l["folders"] if g["id"] == id), None)
        if not g: raise Problem("That group no longer exists")
        if "name" in a: g["name"] = _text(a["name"], "The name")
        if "icon" in a: g["icon"] = _text(a["icon"], "The icon", 200)
        if "apps" in a: g["apps"] = [entries.check_id(x) for x in a["apps"]]
        if "add" in a:
            if g in l["folders"]:
                for f in l["folders"]: f["apps"] = [x for x in f["apps"] if x != a["add"]]
            if a["add"] not in g["apps"]: g["apps"].append(entries.check_id(a["add"]))
        if "remove" in a: g["apps"] = [x for x in g["apps"] if x != a["remove"]]
    elif op == "delete": l["groups"] = [g for g in l["groups"] if g["id"] != id]; l["folders"] = [g for g in l["folders"] if g["id"] != id]
    elif op == "move":
        g = l["groups"]; i = next(i for i, x in enumerate(g) if x["id"] == id); j = max(0, min(len(g) - 1, i + a["by"])); g.insert(j, g.pop(i))
    elif op == "starter": l["groups"] = starter(a["apps"])
    else: raise Problem(f"Unknown launcher action {op}")
    save(LAUNCH, l); return l

CATEGORIES = [  # name, icon, desktop entry categories
    ("Development", "code", {"Development", "IDE", "Building", "Debugger"}), ("Gaming", "sports_esports", {"Game"}),
    ("Multimedia", "play_circle", {"AudioVideo", "Audio", "Video", "Graphics", "Player", "Recorder", "Photography"}),
    ("Internet", "language", {"Network", "WebBrowser", "Email", "Chat"}), ("Productivity", "work", {"Office", "TextEditor", "Calculator", "Education", "Science"}),
    ("System Tools", "settings", {"System", "Settings", "Monitor", "PackageManager"}), ("Utilities", "handyman", {"Utility"})]
def category(cats):
    cats = set(cats); return next((n for n, _, c in CATEGORIES if cats & c), "Other")
def starter(apps):
    out = []
    for n, icon, _ in CATEGORIES: out.append({"id": f"group-{len(out) + 1}", "name": n, "icon": icon, "apps": [a["id"] for a in apps if a["category"] == n]})
    return [*out, {"id": f"group-{len(out) + 1}", "name": "Personal", "icon": "person", "apps": []}]

# ---- shortcuts: entries of their own, so one app can have many
def shortcut(name, command, icon="", folder="", env="", terminal=False, category="Utility", comment="", parent="", id=""):
    args = entries.split(entries.esc(command))
    if not args: raise Problem("Enter a command to run")
    pairs = []
    for line in filter(None, (l.strip() for l in env.replace(";", "\n").split("\n"))):
        if not re.fullmatch(r"[A-Za-z_]\w*=.*", line): raise Problem(f"“{line}” is not NAME=value")
        pairs.append(line)
    if folder and not Path(folder).expanduser().is_dir(): raise Problem(f"The folder {folder} does not exist")
    e = entries.Entry(); i = entries.check_id(id) if id else entries.fresh("aether-shortcut", name)
    for k, v in {"Name": entries.esc(_text(name, "The name")), "Comment": entries.esc(comment.strip()) or None, "Exec": entries.join((["env", *pairs] if pairs else []) + args),
                 "Icon": icons.take(icon) if icon.startswith(("/", "file:")) else icon or "application-x-executable", "Path": entries.esc(str(Path(folder).expanduser())) if folder else None,
                 "Terminal": "true" if terminal else "false", "Categories": re.sub(r"[^A-Za-z0-9;-]", "", category).rstrip(";") + ";", entries.MARK: "shortcut", "X-Aether-Parent": parent or None}.items(): e.set(k, v)
    errors, warnings = entries.check(e)
    if errors: raise Problem("Not saved. " + "; ".join(errors))
    write(USER_APPS / f"{i}.desktop", e.text()); entries.refresh_mime(); return {"id": i, "warnings": warnings}

def forget(id):
    """Take an id out of every list, after its entry is gone for good."""
    d, l = dock(), launcher(); d["pinned"] = [x for x in d["pinned"] if x != id]; d["items"].pop(id, None)
    for g in [*d["folders"].values(), *l["groups"], *l["folders"]]: g["apps"] = [x for x in g["apps"] if x != id]
    for k in ("hidden", "unsearchable", "norecent", "favourites", "order"): l[k] = [x for x in l[k] if x != id]
    save(DOCK, d); save(LAUNCH, l)
def delete_shortcut(id):
    p = USER_APPS / f"{entries.check_id(id)}.desktop"
    if not p.exists() or entries.Entry(p.read_text()).get(entries.MARK) != "shortcut": raise Problem("Only shortcuts made here can be deleted")
    p.unlink(); forget(id); entries.refresh_mime()

# ---- desktop folder
def desktop_dir():
    try: m = re.search(r'^XDG_DESKTOP_DIR="(.*)"', (HOME / ".config/user-dirs.dirs").read_text(), re.M)
    except OSError: m = None
    return Path(m[1].replace("$HOME", str(HOME))) if m else HOME / "Desktop"
def on_desktop(id): return (desktop_dir() / f"{id}.desktop").exists()
def set_desktop(id, on):
    t = desktop_dir() / f"{entries.check_id(id)}.desktop"
    if on:
        src = next((p for p, _ in entries.scan().get(id, [])), None)
        if not src: raise Problem("This application has no desktop entry")
        t.parent.mkdir(exist_ok=True); t.exists() or shutil.copy(src, t); t.chmod(0o755)
    elif t.exists():
        if entries.Entry(t.read_text(errors="replace")).get("Type") != "Application": raise Problem("That file is not an application shortcut")
        t.unlink()

def visibility(id):
    d, l = dock(), launcher()
    try: nodisplay = entries.read(id)["fields"]["NoDisplay"] == "true"
    except Problem: nodisplay = False
    return {"launcher": id not in l["hidden"] and not nodisplay, "dock": id in d["pinned"] or any(id in f["apps"] for f in d["folders"].values()), "desktop": on_desktop(id),
            "search": id not in l["unsearchable"] and not nodisplay, "favourite": id in l["favourites"], "recent": id not in l["norecent"]}
def show(id, where, on):
    if where == "dock": dock_edit("pin" if on else "unpin", id)
    elif where == "desktop": set_desktop(id, on)
    elif where == "favourite": launcher_edit("list", id, name="favourites", on=on)
    elif where == "launcher": launcher_edit("list", id, name="hidden", on=not on)
    elif where == "search":
        if on and entries.read(id)["fields"]["NoDisplay"] == "true": raise Problem("Show it in the launcher first")
        launcher_edit("list", id, name="unsearchable", on=not on)
    elif where == "recent": launcher_edit("list", id, name="norecent", on=not on)
    else: raise Problem("Unknown place")
    return visibility(id)
