"""Every installed application from every source, as one list without duplicates."""
import json, os, re, time
from pathlib import Path
from . import alpm, appimages, custom, entries, flatpaks
from .common import HOME, SHELL, USER_APPS, Problem, cached, load, run, which

USAGE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "aether-shell/usage.json"  # written by the shell when it starts an app
def usage():
    try: return load(USAGE, {}).get("apps", {})
    except Problem: return {}

def _stamp():
    roots = tuple(max((os.stat(d).st_mtime_ns for d in [r] if r.exists()), default=0) for r, _ in entries.roots())
    files = tuple(os.stat(p).st_mtime_ns if p.exists() else 0 for p in (custom.DOCK, custom.LAUNCH, entries.OVERRIDES, appimages.REG, USAGE))
    return (alpm.stamp(), roots, files)
def listing(): return cached("apps", _stamp(), _listing)

def _listing():
    table, owner, loc, over = entries.scan(), alpm.desktops(), alpm.local(), entries.overrides(); firsts, used = alpm.firsts(), usage()
    d, l = custom.dock(), custom.launcher(); pinned = set(d["pinned"]) | {a for f in d["folders"].values() for a in f["apps"]}
    flat = {a["id"]: a for a in flatpaks.listing()}; images = appimages.registry(); rows = []
    for i, found in table.items():
        path, kind = found[0]
        try: e = entries.Entry(path.read_text(errors="replace")); f = e.all()
        except (OSError, Problem): continue
        if f.get("Type", "Application") != "Application" or not f.get("Name"): continue
        back = next((p for p, k in found if k != "user"), None); made = f.get(entries.MARK, ""); pkg = owner.get(str(back), "") if back else ""; p = loc.get(pkg)
        source = "shortcut" if made == "shortcut" else "appimage" if i in images else "flatpak" if i in flat or back and "flatpak" in str(back) else alpm.origin(pkg) if p else "user"
        x = flat.get(i); size = x["size"] if x else p["size"] if p else images[i]["size"] if i in images else 0
        cats = [c for c in f.get("Categories", "").split(";") if c]; crit = alpm.critical(pkg) if pkg else None
        nodisplay = f.get("NoDisplay") == "true"; disabled = f.get("Hidden") == "true"
        t = p["installed"] if p else path.stat().st_mtime
        rows.append({"id": i, "name": entries.unesc(f["Name"]), "generic": entries.unesc(f.get("GenericName", "")), "desc": entries.unesc(f.get("Comment", "")) or (p["desc"] if p else ""), "icon": f.get("Icon", ""), "exec": f.get("Exec", ""),
                     "categories": cats, "category": custom.category(cats), "source": source, "also": [], "pkg": pkg, "version": p["version"] if p else x["version"] if x else "", "size": size, "installed": firsts.get(pkg, t) if p else t, "updated": t,
                     "system": bool(crit) or nodisplay or source not in ("shortcut", "user") and "Settings" in cats, "critical": crit[1] if crit else "", "visible": not nodisplay and not disabled, "disabled": disabled, "hidden": i in l["hidden"], "pinned": i in pinned, "favourite": i in l["favourites"],
                     "changed": i in over, "depends": len(p["depends"]) if p else 0, "used": used.get(i, {}).get("last", 0), "count": used.get(i, {}).get("count", 0), "terminal": f.get("Terminal") == "true",
                     "missing": bool(f.get("TryExec") and not which(f["TryExec"]) and not Path(f["TryExec"]).exists())})
        if i in flat and p: rows[-1]["also"].append("flatpak")
    # the same application from two sources becomes one row that names both
    best, out = {}, []
    for r in sorted(rows, key=lambda r: ({"cachyos": 0, "arch": 0, "other": 1, "aur": 1, "flatpak": 2, "appimage": 3}.get(r["source"], 9), r["id"])):
        k = (r["name"].lower(), r["visible"]); b = best.get(k)
        if b and r["source"] not in ("shortcut", "user") and b["source"] not in ("shortcut", "user", r["source"]) and r["visible"]: b["also"].append(r["source"]); b.setdefault("others", []).append({"id": r["id"], "source": r["source"], "version": r["version"], "size": r["size"]}); continue
        best.setdefault(k, r); out.append(r)
    return sorted(out, key=lambda r: r["name"].lower())

def find(i): return next((a for a in listing() if a["id"] == i), None)
def detail(i):
    a = find(i)
    if not a: raise Problem("This application is no longer installed")
    d, info = custom.dock(), None
    if a["pkg"]: info = alpm.package(a["pkg"]); info["repos"] = [i for i in [alpm.repo(a["pkg"])] if i]
    l = custom.launcher(); shorts = [x for x in listing() if x["source"] == "shortcut" and entries.Entry((USER_APPS / f"{x['id']}.desktop").read_text()).get("X-Aether-Parent") == i]
    return {**a, "entry": entries.read(i), "package": info, "visibility": custom.visibility(i), "dock": d["items"].get(i, {}), "groups": [g["id"] for g in l["groups"] + l["folders"] if i in g["apps"]], "shortcuts": shorts, "related": related(a["pkg"]) if a["pkg"] else []}
def related(pkg):
    """Other installed packages built from the same project, such as language or data parts."""
    need = alpm.reverse()[0]; stem = re.escape(pkg); return sorted({n for n in alpm.local() if re.match(rf"{stem}-", n)} | {d for d in alpm.package(pkg)["resolved"].values() if d and need.get(d) == {pkg}})[:40]

PRIVATE = re.compile(r"Brave|mozilla|firefox|chrom|vivaldi|opera|thunderbird|keyring|kwallet|gnupg|\.ssh|Steam|heroic|lutris|saves?|Code|aether|Signal|discord", re.I)
def _du(p):
    s, out, _ = run(["du", "-skx", "--", p], 60); return int(out.split()[0]) * 1000 if out.split() else 0
def data(i):
    """Folders in your home that carry this application's name. A guess, so nothing is ever chosen for you."""
    a = find(i)
    if not a: raise Problem("This application is no longer installed")
    keys = {i.lower(), i.split(".")[-1].lower(), a["pkg"].lower(), re.sub(r"-(bin|git)$", "", a["pkg"]).lower(), a["name"].lower(), a["name"].lower().replace(" ", ""), a["name"].lower().replace(" ", "-"), entries.program(entries.Entry(f"[Desktop Entry]\nExec={a['exec']}")).rsplit("/", 1)[-1].lower()} - {"", "bin", "env", "sh", "bash", "app", "desktop", "settings", "system", "kitty" if a["pkg"] != "kitty" else "", "firefox" if "firefox" not in a["pkg"] else ""}
    out = []
    for root, kind in ((HOME / ".config", "settings"), (HOME / ".local/share", "data"), (HOME / ".local/state", "data"), (HOME / ".cache", "cache"), (HOME / ".var/app", "data"), (HOME, "settings")):
        if not root.is_dir(): continue
        for p in root.iterdir():
            n = p.name.lower(); n = n[1:] if root == HOME and n.startswith(".") else "" if root == HOME else n
            if n and (n in keys or re.sub(r"(rc|\.conf|\.ini|\.json|\.toml)$", "", n) in keys or re.sub(r"[ -]+", "", n) in keys):
                out.append({"path": str(p), "kind": kind, "size": _du(p), "folder": p.is_dir(), "private": bool(PRIVATE.search(str(p))) and kind != "cache", "modified": p.stat().st_mtime})
        for vendor in ("BraveSoftware", "Microsoft"):
            v = root / vendor
            if vendor.lower().startswith(i.split("-")[0].lower()) and v.is_dir() and not any(x["path"] == str(v) for x in out): out.append({"path": str(v), "kind": kind, "size": _du(v), "folder": True, "private": kind != "cache", "modified": v.stat().st_mtime})
    return out

def overview():
    """The dashboard."""
    from . import jobs, updates
    apps = listing(); loc = alpm.local(); shown = [a for a in apps if a["visible"]]; u = updates.state(); ids = {p: a["id"] for a in shown if (p := a["pkg"])}
    by_day = {}
    for e in alpm.log():
        if e["action"] in ("installed", "upgraded", "removed"): k = time.strftime("%Y-%m-%d", time.localtime(e["time"])); by_day.setdefault(k, {"installed": 0, "upgraded": 0, "removed": 0})[e["action"]] += 1
    days = [time.strftime("%Y-%m-%d", time.localtime(time.time() - 86400 * i)) for i in range(13, -1, -1)]
    pick = lambda key, n=8: [{k: a[k] for k in ("id", "name", "icon", key)} for a in sorted(shown, key=lambda a: -a[key]) if a[key]][:n]
    src = {}
    for a in shown: src[a["source"]] = src.get(a["source"], 0) + 1
    attention = []
    if alpm.lock().exists() and not jobs.busy(): attention.append({"icon": "lock", "text": "A package manager is running, or left its lock behind", "go": "health"})
    if u["restart"]: attention.append({"icon": "restart_alt", "text": "Restart needed. " + u["restart"], "go": "updates"})
    if u["security"]: attention.append({"icon": "shield", "text": f"{u['security']} security update{'s' * (u['security'] != 1)}", "go": "updates"})
    bad = [a for a in shown if a["missing"]]
    for a in bad[:3]: attention.append({"icon": "link_off", "text": f"{a['name']}: its program is missing", "go": "health"})
    o = alpm.orphans()
    if o: attention.append({"icon": "package_2", "text": f"{len(o)} orphaned package{'s' * (len(o) != 1)}, {sum(loc[n]['size'] for n in o if n in loc) / 1e6:.0f} MB", "go": "packages"})
    failed = [j for j in jobs.record()[:20] if j["state"] == "failed" and time.time() - j["finished"] < 7 * 86400]
    if failed: attention.append({"icon": "error", "text": f"{failed[0]['title']} failed", "go": "activity"})
    return {"apps": len(shown), "packages": len(loc), "explicit": sum(p["explicit"] for p in loc.values()), "size": sum(p["size"] for p in loc.values()) + sum(a["size"] for a in apps if a["source"] in ("flatpak", "appimage")), "appSize": sum({a["pkg"] or a["id"]: a["size"] for a in shown}.values()),
            "updates": {"system": len(u["repo"]), "apps": sum(x["app"] for x in u["repo"]), "aur": len(u["aur"]), "flatpak": len(u["flatpak"]), "download": u["download"], "time": u["time"], "security": u["security"]}, "sources": src, "attention": attention, "installed": pick("installed"), "updated": pick("updated"), "used": pick("used"),
            "days": [{"day": k, **by_day.get(k, {"installed": 0, "upgraded": 0, "removed": 0})} for k in days], "largest": [{k: a[k] for k in ("id", "name", "icon", "size")} for a in sorted({a["pkg"] or a["id"]: a for a in shown}.values(), key=lambda a: -a["size"])[:6]], "tools": tools()}
def tools(): return {"flatpak": bool(which("flatpak")), "aur": next((h for h in ("paru", "yay") if which(h)), "")}
