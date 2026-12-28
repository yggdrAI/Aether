"""What takes up space, and which part of it is safe to clear."""
import os, re, shutil, time
from pathlib import Path
from . import alpm, appimages, apps, flatpaks, jobs, packages
from .common import CACHE, HOME, Problem, cached, run, size

def _children(root):
    """Sizes of the folders inside root, on the same disk only."""
    if not root.is_dir(): return []
    out = []
    for l in run(["du", "-xk", "--max-depth=1", "-a", "--", str(root)], 180)[1].splitlines():
        k, _, p = l.partition("\t")
        if p and p != str(root): out.append({"path": p, "name": Path(p).name, "size": int(k) * 1024})
    return sorted(out, key=lambda x: -x["size"])
def _total(p): s, out, _ = run(["du", "-skx", "--", str(p)], 180); return int(out.split()[0]) * 1024 if out.split() else 0
KEEP = {"aether-wall": "Wallpaper previews; made again when needed", "quickshell": "Used by the running desktop"}  # shown with a hint
def _busy():
    """Names inside ~/.cache that a running program has open, or that belong to a running program."""
    root, out = str(HOME / ".cache") + "/", set()
    for p in Path("/proc").glob("[0-9]*"):
        try:
            if p.stat().st_uid != os.getuid(): continue
            out.add((p / "comm").read_text().strip().lower())
            for f in os.scandir(p / "fd"):
                t = os.readlink(f.path)
                if t.startswith(root): out.add(t[len(root):].split("/")[0])
        except OSError: continue
    return out
def _running(name, busy): return name in busy or name.lower()[:15] in busy

def overview():
    disk = shutil.disk_usage("/"); busy = _busy(); loc = alpm.local(); listing = apps.listing(); caches = _children(HOME / ".cache"); data = _children(HOME / ".local/share") + _children(HOME / ".config") + _children(HOME / ".var/app"); pc = packages.cache_info(); flat, runt = flatpaks.listing(), flatpaks.listing(True); images = appimages.scan()
    m = re.search(r"take up ([\d.]+)([BKMGT])", run(["journalctl", "--disk-usage"])[1]); logs = int(float(m[1]) * 1024 ** "BKMGT".index(m[2])) if m else 0; owned = {a["pkg"] for a in listing if a["visible"] and a["pkg"]}
    core = sum(f.stat().st_size for f in Path("/var/lib/systemd/coredump").glob("*") if f.is_file()) if os.access("/var/lib/systemd/coredump", os.R_OK) else 0
    bin_ = HOME / ".local/share/Trash"; trash = _total(bin_) if bin_.is_dir() else 0; data = [d for d in data if d["name"] not in ("Trash", "flatpak")]; tmp = [t for t in _mine("/tmp") + _mine("/var/tmp")]
    big = {}
    for a in listing:
        if a["visible"] and a["size"]: big.setdefault(a["pkg"] or a["id"], a)
    return {"disk": {"total": disk.total, "used": disk.used, "free": disk.free}, "parts": [
                {"key": "apps", "name": "Applications", "size": sum(loc[n]["size"] for n in owned)}, {"key": "system", "name": "System packages", "size": sum(p["size"] for n, p in loc.items() if n not in owned)}, {"key": "flatpak", "name": "Flatpak apps", "size": sum(f["size"] for f in flat)}, {"key": "runtimes", "name": "Flatpak runtimes", "size": sum(f["size"] for f in runt)},
                {"key": "appimages", "name": "AppImages", "size": sum(i["size"] for i in images)}, {"key": "pkgcache", "name": "Package cache", "size": pc["size"]}, {"key": "data", "name": "App settings and data", "size": sum(d["size"] for d in data)}, {"key": "caches", "name": "App caches", "size": sum(c["size"] for c in caches)}, {"key": "logs", "name": "System logs", "size": logs}, {"key": "trash", "name": "Rubbish bin", "size": trash}],
            "caches": [{**c, "running": _running(c["name"], busy), "hint": KEEP.get(c["name"], "")} for c in caches if c["size"] > 100_000][:40], "data": data[:24], "largestApps": [{k: a[k] for k in ("id", "name", "icon", "size", "source")} for a in sorted(big.values(), key=lambda a: -a["size"])[:20]],
            "largestPackages": [{"name": p["name"], "size": p["size"], "critical": (alpm.critical(p["name"]) or ("", ""))[1]} for p in sorted(loc.values(), key=lambda p: -p["size"])[:24]], "packageCache": pc, "logs": logs, "crashes": core, "trash": trash, "temporary": {"size": sum(t["size"] for t in tmp), "count": len(tmp)}, "tips": _tips(pc, caches, logs, trash)}
def _mine(root):
    out = []
    for p in Path(root).iterdir():
        try:
            s = p.lstat()
            if s.st_uid == os.getuid() and not p.is_symlink(): out.append({"path": str(p), "size": _total(p) if p.is_dir() else s.st_size, "age": time.time() - s.st_mtime})
        except OSError: continue
    return out
def _tips(pc, caches, logs, trash):
    out = []
    if pc["old"] or pc["gone"]: out.append({"key": "pkgcache", "text": f"{pc['old'] + pc['gone']} old package files can go. The newest {pc['keep']} versions stay for going back."})
    if (o := alpm.orphans()): out.append({"key": "orphans", "text": f"{len(o)} packages were installed for something that is gone ({size(sum(alpm.local()[n]['size'] for n in o if n in alpm.local()))})."})
    if caches and caches[0]["size"] > 300e6: out.append({"key": "caches", "text": f"{caches[0]['name']} keeps {size(caches[0]['size'])} of cache. It is made again when needed."})
    if logs > 500e6: out.append({"key": "logs", "text": f"System logs use {size(logs)}. 200 MB is plenty for troubleshooting."})
    if trash > 100e6: out.append({"key": "trash", "text": f"The rubbish bin holds {size(trash)}."})
    return out

def clean_caches(pick):
    """Only folders directly inside ~/.cache, chosen one by one, never while their program runs."""
    root = HOME / ".cache"; items, busy = [], _busy()
    for n in pick:
        p = root / n
        if "/" in n or n in ("", ".", "..") or p.is_symlink() or not p.exists(): raise Problem(f"Not a cache: {n}")
        if n == CACHE.name: raise Problem("This is the application manager's own cache, which is in use")
        if _running(n, busy): raise Problem(f"{n} is running. Close it first.")
        items.append({"name": n, "action": "delete", "old": "", "new": "", "size": _total(p), "download": 0, "note": "", "critical": "", "origin": ""})
    if not items: raise Problem("Choose at least one cache")
    return jobs.plan("clean", "Clear application caches", [jobs.step("Clear", ["/usr/bin/rm", "-rf", "--one-file-system", "--", *(str(root / n) for n in pick)])], items, "Clear", [("note", "Caches only: settings, profiles, documents and saved games are elsewhere and are not touched."), ("note", "Apps may start slower once while they fill their cache again.")], facts=[["Space freed", size(sum(i["size"] for i in items))]])
def clean_logs(mb=200): return jobs.plan("clean", "Shorten system logs", [jobs.step("Shorten", ["/usr/bin/journalctl", f"--vacuum-size={int(mb)}M"], True)], [], "Shorten", [("note", f"Keeps the newest {int(mb)} MB.")])
def empty_trash(): return jobs.plan("clean", "Empty the rubbish bin", [jobs.step("Empty", ["/usr/bin/gio", "trash", "--empty"])], [{"name": p["name"], "action": "delete", "old": "", "new": "", "size": p["size"], "download": 0, "note": "", "critical": "", "origin": ""} for p in _children(HOME / ".local/share/Trash/files")], "Empty for good", [("danger", "These files cannot be brought back.")], phrase="empty", danger=True)
SAFE_ROOTS = [HOME / ".config", HOME / ".local/share", HOME / ".local/state", HOME / ".cache", HOME / ".var/app"]
def clean_data(app, paths):
    """Move an app's own settings to the rubbish bin. Only paths apps.data() found for that app are accepted."""
    known = {d["path"]: d for d in apps.data(app)}; pick = [known[p] for p in paths if p in known]
    if not pick or len(pick) != len(paths): raise Problem("Choose from the listed folders")
    for d in pick:
        if Path(d["path"]).is_symlink(): raise Problem(f"{d['path']} is a link; remove it by hand")
    private = [d for d in pick if d["private"]]; w = [("danger", f"Contains personal data such as profiles, sign-ins or saved games: {', '.join(d['path'].replace(str(HOME), '~') for d in private)}")] if private else []
    return jobs.plan("clean", f"Remove settings of {apps.find(app)['name']}", [jobs.step("Move to the rubbish bin", ["/usr/bin/gio", "trash", "--", *(d["path"] for d in pick)])], [{"name": d["path"].replace(str(HOME), "~"), "action": "remove", "old": "", "new": "", "size": d["size"], "download": 0, "note": d["kind"], "critical": "", "origin": ""} for d in pick], "Move to bin",
                     [*w, ("note", "Goes to the rubbish bin, so you can bring it back until you empty it."), ("warn", "Close the app first. It starts like new afterwards.")], phrase=apps.find(app)["name"], danger=True)
