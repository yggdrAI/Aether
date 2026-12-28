"""What starts with the desktop: XDG autostart entries, your systemd services and Hyprland's own list."""
import re, shutil, time
from pathlib import Path
from . import entries
from .common import DATA, HOME, Problem, run, which, write

USER, SYS = HOME / ".config/autostart", Path("/etc/xdg/autostart"); LUA = HOME / ".config/hypr/config/autostart.lua"
CORE = re.compile(r"dbus-update-activation|aether-shell|xhost"); SERVICES = re.compile(r"^(aether-|pipewire|wireplumber|xdg-|dbus|gnome-keyring|p11-|hypr)")
LINE = re.compile(r'^(\s*)(-- *off: )?(hl\.exec_cmd\()"((?:[^"\\]|\\.)*)"(\).*)$')
def _backup(p):
    if p.exists(): d = DATA / "file-backups"; d.mkdir(exist_ok=True); shutil.copy2(p, d / f"{p.name}.{int(time.time())}")
def _xdg():
    out = {}
    for root, kind in ((SYS, "system"), (USER, "user")):
        for p in sorted(root.glob("*.desktop")) if root.is_dir() else []:
            e = entries.Entry(p.read_text(errors="replace")).all(); was = out.get(p.stem); desk = lambda k: [x for x in e.get(k, "").split(";") if x]
            here = not (desk("OnlyShowIn") and "Hyprland" not in desk("OnlyShowIn")) and "Hyprland" not in desk("NotShowIn")
            gone = bool(e.get("TryExec") and not which(e["TryExec"]) and not Path(e["TryExec"]).exists())
            out[p.stem] = {"key": "xdg:" + p.stem, "kind": "xdg", "name": e.get("Name") or was and was["name"] or p.stem, "icon": e.get("Icon") or (was or {}).get("icon", ""), "command": entries.unesc(e.get("Exec", "")) or (was or {}).get("command", ""), "path": str(p), "system": bool(was) or kind == "system", "removable": kind == "user" and not was,
                           "on": e.get("Hidden") != "true" and e.get("X-GNOME-Autostart-enabled") != "false" and here and not gone, "note": "" if here else "Only for other desktops", "locked": not here or gone, "desc": e.get("Comment", "")}
    return list(out.values())
def _services():
    out = []
    for l in run(["systemctl", "--user", "list-unit-files", "--type=service", "--state=enabled,disabled", "--no-legend", "--plain", "--no-pager"])[1].splitlines():
        n, state = l.split()[:2]
        if "@" in n or state == "disabled" and not (HOME / ".config/systemd/user" / n).exists(): continue
        core = bool(SERVICES.match(n)); out.append({"key": "service:" + n, "kind": "service", "name": n[:-8], "icon": "", "command": "", "path": str(HOME / ".config/systemd/user" / n) if (HOME / ".config/systemd/user" / n).exists() else "/usr/lib/systemd/user/" + n, "on": state == "enabled", "system": core, "removable": False, "locked": core, "note": "Part of the desktop" if core else "", "desc": ""})
    return out
def _hypr():
    out = []
    for n, l in enumerate(LUA.read_text().split("\n") if LUA.exists() else []):
        if m := LINE.match(l): c = m[4].replace('\\"', '"').replace("\\\\", "\\"); core = bool(CORE.search(c)); out.append({"key": f"hypr:{n}", "kind": "hypr", "name": c.split()[0].rsplit("/", 1)[-1] if c.split() else c, "icon": "", "command": c, "path": f"{LUA}:{n + 1}", "on": not m[2], "system": core, "removable": not core, "locked": core, "note": "Part of the desktop" if core else "", "desc": ""})
        elif re.match(r"^\s*hl\.exec_cmd\(", l): out.append({"key": f"hypr:{n}", "kind": "hypr", "name": "Desktop shell" if "aether-shell" in l else "Custom line", "icon": "", "command": l.strip(), "path": f"{LUA}:{n + 1}", "on": True, "system": True, "removable": False, "locked": True, "note": "Part of the desktop" if CORE.search(l) else "Edit this line in the file", "desc": ""})
    return out
def listing(): return sorted(_xdg() + _services() + _hypr(), key=lambda x: (x["locked"], not x["on"], x["name"].lower()))
def _get(key):
    x = next((x for x in listing() if x["key"] == key), None)
    if not x: raise Problem("That startup item no longer exists")
    if x["locked"]: raise Problem(f"{x['name']} is protected: {x['note'] or 'its program is not installed'}")
    return x
def toggle(key, on):
    x = _get(key); kind, _, i = key.partition(":")
    if kind == "service": run(["systemctl", "--user", "enable" if on else "disable", i], check=True)  # takes effect at the next login
    elif kind == "hypr": _lua(int(i), x["command"], on=on)
    else:
        p, s = USER / f"{i}.desktop", SYS / f"{i}.desktop"; _backup(p); e = entries.Entry((p if p.exists() else s).read_text(errors="replace")); e.set("Hidden", None if on else "true"); e.set("X-GNOME-Autostart-enabled", None)
        if on and s.exists() and e.text() == entries.Entry(s.read_text(errors="replace")).text(): p.unlink(missing_ok=True)
        else: write(p, e.text())
    return listing()
def edit(key, command):
    x = _get(key); command = command.strip(); args = entries.split(entries.esc(command))
    if not args: raise Problem("Enter a command")
    if not (which(args[0]) or Path(args[0]).is_file()): raise Problem(f"The program “{args[0]}” was not found")
    kind, _, i = key.partition(":")
    if kind == "hypr": _lua(int(i), x["command"], command=command)
    elif kind == "xdg": p, s = USER / f"{i}.desktop", SYS / f"{i}.desktop"; _backup(p); e = entries.Entry((p if p.exists() else s).read_text(errors="replace")); e.set("Exec", entries.esc(command)); write(p, e.text())
    else: raise Problem("Services are edited in their own files")
    return listing()
def add(id="", name="", command=""):
    if id:
        src = next((p for p, _ in entries.scan().get(entries.check_id(id), [])), None)
        if not src: raise Problem("This application has no desktop entry")
        e = entries.Entry(src.read_text(errors="replace")); stem = id; e.set(entries.MARK, None)
        for k in ("NoDisplay", "Hidden", "DBusActivatable"): e.set(k, None)
        e.set("Exec", re.sub(r"\s*%[fFuUick]", "", e.get("Exec")))
    else:
        args = entries.split(entries.esc(command.strip()))
        if not args or not name.strip(): raise Problem("Enter a name and a command")
        if not (which(args[0]) or Path(args[0]).is_file()): raise Problem(f"The program “{args[0]}” was not found")
        e = entries.Entry(); e.set("Name", entries.esc(name.strip())); e.set("Exec", entries.esc(command.strip())); stem = "aether-" + entries.slug(name)
    p = USER / f"{stem}.desktop"
    if p.exists() and entries.Entry(p.read_text()).get("Hidden") != "true": raise Problem("Already starts with the desktop")
    _backup(p); write(p, e.text()); return listing()
def remove(key):
    x = _get(key); kind, _, i = key.partition(":")
    if not x["removable"]: raise Problem("This comes from a package. Switch it off instead.")
    if kind == "hypr": _lua(int(i), x["command"], command=None)
    else: _backup(USER / f"{i}.desktop"); (USER / f"{i}.desktop").unlink()
    return listing()
def _lua(n, was, on=None, command=""):
    """Change exactly one hl.exec_cmd line; keep the file only if it is still valid Lua."""
    old = LUA.read_text(); lines = old.split("\n"); m = LINE.match(lines[n]) if n < len(lines) else None
    if not m or m[4].replace('\\"', '"').replace("\\\\", "\\") != was: raise Problem("The file changed meanwhile. Try again.")
    if command is None: del lines[n]
    else: c = (command or was).replace("\\", "\\\\").replace('"', '\\"'); off = bool(m[2]) if on is None else not on; lines[n] = f'{m[1]}{"-- off: " if off else ""}{m[3]}"{c}"{m[5]}'
    new = "\n".join(lines)
    if which("luac"):
        s, _, err = run(["luac", "-p", "-"], text=new)
        if s: raise Problem("Not saved, the file would no longer be valid: " + err.strip())
    _backup(LUA); write(LUA, new)
