"""Flatpak, through its own command line tool."""
import configparser, re, shutil
from pathlib import Path
from . import jobs
from .common import DATA_HOME, HOME, Problem, run, size, which
from .jobs import step

ID = re.compile(r"^[A-Za-z_][\w-]*(\.[\w-]+){2,}$"); REMOTE = re.compile(r"^[A-Za-z0-9][\w.-]*$")
def there(): return bool(which("flatpak"))
def need():
    if not there(): raise Problem("Flatpak is not installed. Set it up on the Flatpak page.")
def _id(i):
    if not isinstance(i, str) or not ID.match(i): raise Problem(f"Not a Flatpak application: {i!r}")
    return i
def _rows(*args, cols):
    s, out, err = run(["flatpak", *args, "--columns=" + ",".join(cols)], 90)
    if s: raise Problem(err.replace("error: ", "").strip()[-300:])
    return [dict(zip(cols, (l.split("\t") + [""] * len(cols))[:len(cols)])) for l in out.splitlines() if l.strip()]
def _bytes(t):
    m = re.match(r"([\d.,]+)\s*([kMGT]?)i?B?", t.replace("\xa0", " ")); return int(float(m[1].replace(",", ".")) * {"": 1, "k": 1e3, "M": 1e6, "G": 1e9, "T": 1e12}[m[2]]) if m else 0
def listing(runtimes=False):
    if not there(): return []
    out = []
    for r in _rows("list", "--runtime" if runtimes else "--app", cols=["application", "name", "description", "version", "branch", "origin", "installation", "size", "runtime"]):
        d = HOME / ".var/app" / r["application"]; out.append({**r, "id": r["application"], "size": _bytes(r["size"]), "data": str(d) if d.is_dir() else ""})
    return out
def remotes(): return _rows("remotes", cols=["name", "title", "url", "options"]) if there() else []
def updates():
    have = {r["id"]: r for r in listing() + listing(True)}
    return [{"name": r["application"], "title": r["name"] or r["application"], "old": have.get(r["application"], {}).get("version", ""), "new": r["version"], "download": _bytes(r["download-size"]), "remote": r["origin"]} for r in _rows("remote-ls", "--updates", cols=["application", "name", "version", "download-size", "origin"]) if r["application"] in have] if there() else []
def _it(n, action, **k): return {"name": n, "action": action, "old": "", "new": "", "size": 0, "download": 0, "note": "", "critical": "", "origin": "flatpak", **k}

def install(i, remote="flathub"):
    need(); _id(i)
    if not REMOTE.match(remote) or remote not in [r["name"] for r in remotes()]: raise Problem(f"There is no Flatpak source called {remote}")
    s, meta, err = run(["flatpak", "remote-info", "--show-metadata", remote, i], 60)
    if s: raise Problem(err.replace("error: ", "").strip())
    t = run(["flatpak", "remote-info", remote, i], 60)[1]; get = lambda k: (re.search(rf"^\s*{k}(?: Size)?:\s*(.+)$", t, re.M) or ["", ""])[1]
    perms = explain(_parse(meta)); warnings = [("warn" if p["risk"] else "note", p["text"]) for p in perms if p["on"]]
    return jobs.plan("install", f"Install {i.split('.')[-1]} from {remote}", [step("Install", [which("flatpak"), "install", "-y", "--noninteractive", remote, i])], [_it(i, "install", new=get("Version"), size=_bytes(get("Installed")), download=_bytes(get("Download")))], "Install", warnings,
                     facts=[["Download", get("Download") or "unknown"], ["Installed size", get("Installed") or "unknown"], ["Runtime", get("Runtime").split("/")[0]]], extra={"origin": "flatpak", "permissions": perms})
def uninstall(ids, data=False):
    need(); [_id(i) for i in ids]; have = {r["id"]: r for r in listing() + listing(True)}
    if (m := [i for i in ids if i not in have]): raise Problem(f"{m[0]} is not installed")
    w = [("danger", "Also deletes everything these apps saved in ~/.var/app, including settings and saved games.")] if data else [("note", "Data in ~/.var/app is kept.")]
    return jobs.plan("remove", f"Uninstall {', '.join(have[i]['name'] or i for i in ids)}", [step("Uninstall", [which("flatpak"), "uninstall", "-y", "--noninteractive", *(["--delete-data"] if data else []), *ids])], [_it(i, "remove", old=have[i]["version"], size=have[i]["size"]) for i in ids], "Uninstall", w,
                     phrase=ids[0] if data else "", facts=[["Space freed", size(sum(have[i]["size"] for i in ids))]], danger=True)
def update(ids=()):
    need(); [_id(i) for i in ids]; u = [x for x in updates() if not ids or x["name"] in ids]
    if not u: raise Problem("Flatpak apps are up to date")
    return jobs.plan("upgrade", "Update Flatpak apps", [step("Update", [which("flatpak"), "update", "-y", "--noninteractive", *ids])], [_it(x["name"], "upgrade", old=x["old"], new=x["new"], download=x["download"]) for x in u], "Update", facts=[["Download", size(sum(x["download"] for x in u))]])
def unused():
    need(); s, out, _ = run(["flatpak", "uninstall", "--unused"], 60); found = re.findall(r"^\s*\d+\.\s+(?:\[.\]\s+)?(\S+)\s+(\S+)", out, re.M)
    if not found: raise Problem("There are no unused runtimes")
    return jobs.plan("clean", "Remove unused Flatpak runtimes", [step("Remove", [which("flatpak"), "uninstall", "--unused", "-y", "--noninteractive"])], [_it(n, "remove", old=v) for n, v in found], "Remove", [("note", "Flatpak chose these: no installed app uses them.")])
def repair():
    need(); return jobs.plan("repair", "Repair Flatpak", [step("Repair system apps", [which("flatpak"), "repair"], True), step("Repair your apps", [which("flatpak"), "repair", "--user"])], [], "Repair", [("note", "Checks every Flatpak file. Damaged files are deleted and downloaded again. App data is not touched.")])
def add_remote(name, url):
    need()
    if not REMOTE.match(name) or not re.fullmatch(r"https://[^\s'\"]+", url): raise Problem("Enter a short name and an https:// address")
    return jobs.plan("source", f"Add the Flatpak source {name}", [step("Add", [which("flatpak"), "remote-add", "--if-not-exists", name, url])], [_it(name, "add", note=url)], "Add", [] if "flathub.org" in url else [("danger", "Apps from this source are only as trustworthy as whoever runs it.")])
def remove_remote(name):
    need(); r = next((r for r in remotes() if r["name"] == name), None)
    if not r: raise Problem("That source no longer exists")
    used = [a["name"] or a["id"] for a in listing() if a["origin"] == name]
    return jobs.plan("source", f"Remove the Flatpak source {name}", [step("Remove", [which("flatpak"), "remote-delete", name])], [_it(name, "remove", note=r["url"])], "Remove", blocked=f"Still used by {', '.join(used[:5])}" if used else "", danger=True)

# ---- permissions. Overrides are per user and never change the app itself.
GROUPS = [  # key, section, value, label, what it means, risky
    ("network", "shared", "network", "Network", "Use the internet and your local network", False), ("ipc", "shared", "ipc", "Shared memory", "Share memory with other programs, needed by X11 apps", False),
    ("wayland", "sockets", "wayland", "Windows", "Show windows", False), ("x11", "sockets", "x11", "X11 windows", "Under X11 it can watch keys typed in other X11 apps", True), ("fallback-x11", "sockets", "fallback-x11", "X11 if there is no Wayland", "Not used on this desktop", False),
    ("pulseaudio", "sockets", "pulseaudio", "Sound and microphone", "Play sound and record from the microphone. Flatpak cannot separate the two", True), ("session-bus", "sockets", "session-bus", "All session services", "Talk to every program of yours. This removes most of the sandbox", True),
    ("system-bus", "sockets", "system-bus", "All system services", "Talk to every system service", True), ("ssh-auth", "sockets", "ssh-auth", "SSH keys", "Use your SSH keys", True), ("cups", "sockets", "cups", "Printers", "Print", False),
    ("dri", "devices", "dri", "Graphics card", "Use the graphics card for drawing", False), ("all", "devices", "all", "All devices", "Every device, including the camera, controllers and USB", True), ("kvm", "devices", "kvm", "Virtual machines", "Use hardware virtualisation", False),
    ("host", "filesystems", "host", "All files", "Read and change all your files and most of the system's", True), ("home", "filesystems", "home", "Home folder", "Read and change everything in your home folder", True),
    ("xdg-download", "filesystems", "xdg-download", "Downloads", "Read and change your Downloads folder", False), ("xdg-documents", "filesystems", "xdg-documents", "Documents", "Read and change your Documents folder", False), ("xdg-pictures", "filesystems", "xdg-pictures", "Pictures", "Read and change your Pictures folder", False)]
def _parse(text):
    c = configparser.RawConfigParser(strict=False, delimiters=("=",)); c.optionxform = str
    try: c.read_string(text)
    except configparser.Error: return {}
    return {k: [x for x in c.get("Context", k, fallback="").split(";") if x] for k in ("shared", "sockets", "devices", "filesystems", "features")} | {"bus": dict(c.items("Session Bus Policy")) if c.has_section("Session Bus Policy") else {}}
def explain(ctx, over=None):
    out = []; over = over or {}
    for key, sec, val, label, why, risk in GROUPS:
        base = any(v.split(":")[0] == val for v in ctx.get(sec, [])); now = base
        for v in over.get(sec, []):
            if v.lstrip("!").split(":")[0] == val: now = not v.startswith("!")
        mode = next((v.split(":")[1] for v in ctx.get(sec, []) if v.split(":")[0] == val and ":" in v), "")
        out.append({"key": key, "label": label, "why": why + (" (read only)" if mode == "ro" else ""), "risk": risk, "on": now, "default": base, "group": sec, "text": f"{label}: {why.lower() if why[1:2].islower() else why}"})
    for v in ctx.get("filesystems", []):
        if v.split(":")[0] not in ("host", "home", "xdg-download", "xdg-documents", "xdg-pictures"): out.append({"key": "fs:" + v, "label": v.split(":")[0], "why": "Folder" + (", read only" if v.endswith(":ro") else ""), "risk": False, "on": "!" + v.split(":")[0] not in over.get("filesystems", []), "default": True, "group": "filesystems", "text": f"Folder {v}"})
    return out
def _store(i):
    """Answers you gave to portal questions (camera, background, ...)."""
    out = {}
    for table, key in (("devices", "camera"), ("devices", "microphone"), ("background", "background")):
        s, t, _ = run(["gdbus", "call", "--session", "--dest", "org.freedesktop.impl.portal.PermissionStore", "--object-path", "/org/freedesktop/impl/portal/PermissionStore", "--method", "org.freedesktop.impl.portal.PermissionStore.Lookup", table, key], 10)
        m = re.search(rf"'{re.escape(i)}': \['(\w+)'", t); out[key] = m[1] if m else "ask"
    return out
def permissions(i):
    need(); _id(i); s, meta, err = run(["flatpak", "info", "--show-metadata", i])
    if s: raise Problem(err.strip())
    over = _parse(run(["flatpak", "override", "--user", "--show", i])[1]); return {"id": i, "list": explain(_parse(meta), over), "portals": _store(i), "changed": any(v for v in over.values())}
def set_permission(i, key, on):
    need(); _id(i)
    if key.startswith("fs:"):
        v = key[3:]
        if v not in [x["key"][3:] for x in permissions(i)["list"]]: raise Problem("Unknown folder")
        arg = f"--{'filesystem' if on else 'nofilesystem'}={v if on else v.split(':')[0]}"
    else:
        g = next((g for g in GROUPS if g[0] == key), None)
        if not g: raise Problem("Unknown permission")
        arg = f"--{({'shared': ('share', 'unshare'), 'sockets': ('socket', 'nosocket'), 'devices': ('device', 'nodevice'), 'filesystems': ('filesystem', 'nofilesystem')}[g[1]])[0 if on else 1]}={g[2]}"
    run(["flatpak", "override", "--user", arg, i], check=True); return permissions(i)
def set_portal(i, key, value):
    need(); _id(i); table = {"camera": "devices", "microphone": "devices", "background": "background"}.get(key)
    if not table or value not in ("yes", "no", "ask"): raise Problem("Unknown permission")
    if value == "ask": run(["flatpak", "permission-remove", table, key, i])
    else: run(["flatpak", "permission-set", table, key, i, value], check=True)
    return permissions(i)
def reset(i): need(); _id(i); run(["flatpak", "override", "--user", "--reset", i], check=True); return permissions(i)
