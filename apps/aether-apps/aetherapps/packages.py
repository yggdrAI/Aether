"""Plans for pacman: what an install, removal or upgrade would really do, before it is allowed to."""
import re, time
from pathlib import Path
from . import alpm, jobs
from .alpm import CONF_ARGS
from .common import HOME, Problem, names, run, settings, size
from .jobs import pacman, step

SNAPSHOTS = lambda: "snap-pac" in alpm.local()
def _item(n, action, **k): c = alpm.critical(n); return {"name": n, "action": action, "critical": c[1] if c else "", "old": "", "new": "", "size": 0, "download": 0, "note": "", "origin": "", **k}
KERNEL = re.compile(r"linux(-(?!.*(headers|firmware|nvidia|zfs|docs|api))[a-z0-9-]+)?")

def _removal(pk, unused):
    s, out, err = run(pacman("-Rs" if unused else "-R", "--print", "--print-format", "%n\t%v\t%s", "--", *pk))
    if s: raise Problem(err.replace("error: ", "").strip() or "pacman refused this removal")
    return [l.split("\t")[:2] for l in out.splitlines() if "\t" in l]

def remove(pk, unused=False, dependents=False):
    names(pk); loc = alpm.local(); need, opt = alpm.reverse()
    if (missing := [p for p in pk if p not in loc]): raise Problem(f"{', '.join(missing)}: not installed")
    if (core := [p for p in pk if (alpm.critical(p) or ("",))[0] == "refuse"]):
        return jobs.plan("remove", f"Uninstall {_few(pk)}", [], [_item(p, "remove", old=loc[p]["version"], size=loc[p]["size"]) for p in pk], blocked=f"{_few(core)} is part of the operating system ({alpm.critical(core[0])[1].lower()}). The application manager never removes it.")
    asked, todo, also = set(pk), list(pk), []
    while todo:
        for r in need.get(todo.pop(), ()):
            if r not in asked: asked.add(r); also.append(r); todo.append(r)
    warnings, blocked, phrase = [], "", ""
    if also and not dependents:
        return jobs.plan("remove", f"Uninstall {_few(pk)}", [], [_item(p, "remove", old=loc[p]["version"], size=loc[p]["size"]) for p in pk], blocked=f"{'Another package needs' if len(also) == 1 else f'{len(also)} other packages need'} this: {_few(sorted(also), 12)}.",
                         extra={"dependents": sorted(also)})
    target = [*pk, *also]; result = _removal(target, unused); got = [n for n, _ in result]
    items = [_item(n, "remove", old=v, size=loc[n]["size"], note="" if n in pk else "needs a package you are removing" if n in also else "no longer needed") for n, v in result]
    refuse = [i for i in items if alpm.critical(i["name"]) and alpm.critical(i["name"])[0] == "refuse"]; danger = [i for i in items if i["critical"] and i not in refuse]
    swept = [i for i in danger if i["name"] not in pk]
    kernels = [n for n in loc if KERNEL.fullmatch(n)]
    if refuse: blocked = f"This would remove part of the operating system: {_few([i['name'] for i in refuse], 8)}. The application manager never does that."
    elif kernels and not set(kernels) - set(got): blocked = "This is the only kernel. Without it the computer cannot start."
    elif swept: blocked = f"This would also remove {_few([i['name'] for i in swept], 8)}, which your desktop uses. " + ("Uninstall without unused dependencies instead." if unused else "")
    elif danger:
        phrase = pk[0]; warnings.append(("danger", f"{danger[0]['critical']}: removing {_few([i['name'] for i in danger])} can stop your desktop or computer from working."))
    if also: warnings.append(("danger", f"{len(also)} packages that need this will be removed too.")); phrase = phrase or pk[0]
    o = sorted({r for p in got for r in opt.get(p, ())} - set(got))
    if o: warnings.append(("note", f"Optional for {_few(o, 8)}. {'They keep' if len(o) > 1 else 'It keeps'} working, possibly without some features."))
    if (b := [f for p in got for f in alpm.files(p)[1] if Path(f).exists()]): warnings.append(("note", f"System configuration you changed is kept as .pacsave files ({len(b)} candidate{'s' * (len(b) != 1)})."))
    warnings.append(("note", "Your settings and data in your home folder are kept."))
    def verify():
        try: same = sorted(n for n, _ in _removal(target, unused)) == sorted(got)
        except Problem: same = False
        if not same: raise Problem("Installed packages changed since you reviewed this. Review it again.")
    return jobs.plan("remove", f"Uninstall {_few(pk)}", [step("Uninstall", pacman("-Rs" if unused else "-R", "--noconfirm", "--", *target), True)], items, "Uninstall", warnings, blocked, phrase,
                     [["Space freed", size(sum(i["size"] for i in items))], ["Packages", len(items)]], verify=verify, danger=True)

def _few(l, n=3): l = list(l); return ", ".join(l[:n]) + (f" and {len(l) - n} more" if len(l) > n else "")

def _resolve(args, extra=()):
    s, out, err = run(pacman(*extra, args[0], "--print", "--print-format", "%n\t%v\t%r\t%s", *args[1:]))
    if s: raise Problem(jobs.explain(err) or err.replace("error: ", "").strip())
    return [l.split("\t") for l in out.splitlines() if l.count("\t") == 3]
def _incoming(rows, table, asked=()):
    loc = alpm.local(); out = []
    for n, v, r, _ in rows:
        t = table.get(n) or {}; old = loc.get(n)
        o = "cachyos" if r.startswith("cachyos") else "arch"
        out.append(_item(n, "upgrade" if old else "install", old=old["version"] if old else "", new=v, size=t.get("size", 0) - (old["size"] if old else 0), download=0 if _have(n, v) else t.get("download", 0), origin=o,
                         note="reinstall" if old and old["version"] == v else "" if old or n in asked else "needed by it" if asked else "new"))
    return out
def _have(n, v): return any(Path(d).glob(f"{n}-{v}-*.pkg.tar.zst") and any(Path(d).glob(f"{n}-{v}-*.pkg.tar.zst")) for d in alpm.conf("CacheDir"))
def _facts(items): return [["Download", size(sum(i["download"] for i in items))], ["Disk space", ("+" if (d := sum(i["size"] for i in items)) >= 0 else "−") + size(abs(d))], ["Packages", len(items)]]

def install(pk, reinstall=False, asdeps=False):
    names(pk); table = alpm.sync()
    if (missing := [p for p in pk if p not in table]): raise Problem(f"{', '.join(missing)}: not in the official repositories")
    behind = alpm.pending(); args = ["-Su" if behind else "-S", *([] if reinstall else ["--needed"])]
    items = _incoming(_resolve([*args, "--", *pk]), table, pk); warnings = []
    if not items: raise Problem("Already installed and up to date")
    if behind: warnings.append(("warn", f"{len(behind)} installed packages are behind your package lists, so they are updated in the same step. Installing alone would be a partial upgrade, which can break programs."))
    if (c := [i["name"] for i in items if i["critical"] in ("Kernel", "Graphics driver", "Boot")]): warnings.append(("danger", f"Changes the kernel, boot or graphics: {_few(c, 6)}"))
    clash = _conflicts(items)
    if clash: warnings.append(("danger", f"Conflicts with {_few(clash, 5)}, which you have installed. pacman will stop rather than replace it. Uninstall that first if you want this."))
    if SNAPSHOTS(): warnings.append(("note", "A system snapshot is taken before and after, so this can be rolled back."))
    return jobs.plan("install", f"{'Reinstall' if reinstall else 'Install'} {_few(pk)}", [step("Install", pacman(*args, "--noconfirm", *(["--asdeps"] if asdeps else []), "--", *pk), True)], items, "Reinstall" if reinstall else "Install", warnings,
                     phrase=pk[0] if c and not reinstall else "", facts=_facts(items), extra={"origin": alpm.origin(pk[0])})

def _clashes(want, pkg):
    """Does this installed package fall under a conflict such as poppler<0.10.5? Same rules as pacman."""
    m = re.fullmatch(r"([^<>=]+)(?:(<=|>=|=|<|>)(.+))?", want)
    if not m: return False
    name, op, ver = m.groups()
    have = [pkg["version"]] if pkg["name"] == name else [x.partition("=")[2] for x in pkg["provides"] if alpm.bare(x) == name]
    if not op: return bool(have)
    for v in filter(None, have):
        if "-" not in ver: v = v.rsplit("-", 1)[0]
        c = int(run(["vercmp", v, ver])[1] or 0)
        if {"<": c < 0, "<=": c <= 0, "=": c == 0, ">=": c >= 0, ">": c > 0}[op]: return True
    return False

def _conflicts(items):
    new = [i["name"] for i in items if i["action"] == "install"]
    if not new: return []
    out, loc, prov = set(), alpm.local(), alpm.providers()
    for l in run(["expac", *CONF_ARGS, "-S", "-l", " ", "%n\t%H\t%R", *new])[1].splitlines():
        n, c, r = (l.split("\t") + ["", ""])[:3]
        gone = {alpm.bare(x) for x in r.split()}
        for x in c.split():
            for o in {alpm.bare(x), *prov.get(alpm.bare(x), [])}:
                if o != n and o in loc and o not in gone and _clashes(x, loc[o]): out.add(o)
    return sorted(out)

def upgrade():
    """The only way repository packages are updated: all of them, as Arch requires."""
    from . import updates
    u = updates.state(); table, rows, warnings = updates.preview(); items = _incoming(rows, table)
    if not items: raise Problem("Everything is up to date")
    sec = {x["name"]: x.get("security") for x in u.get("repo", [])}
    for i in items:
        if sec.get(i["name"]): i["note"] = "security: " + sec[i["name"]]["severity"].lower()
    core = [i["name"] for i in items if i["critical"] in ("Kernel", "Graphics driver", "Boot") and i["action"] == "upgrade"]
    if core: warnings.append(("warn", f"Includes the kernel, boot or graphics: {_few(core, 6)}. Restart afterwards."))
    if SNAPSHOTS(): warnings.append(("note", "A system snapshot is taken before and after, so this can be rolled back from the boot menu."))
    for n in updates.news(): warnings.append(("warn", f"Arch news, {n['date']}: {n['title']}  {n['link']}"))
    return jobs.plan("upgrade", "Update the system", [step("Update", pacman("-Syu", "--noconfirm"), True)], items, "Update", warnings, facts=_facts(items), extra={"note": "pacman checks the servers again when it runs, so a package released in the last minutes may be added."})

def orphans():
    o = alpm.orphans()
    if not o: raise Problem("There are no orphaned packages")
    p = remove(o, True)
    if p["blocked"]:  # keep what the desktop or system uses, offer the rest
        keep = [n for n in o if not alpm.critical(n)]
        if not keep: return p
        p = remove(keep, False)
    p["title"] = "Remove orphaned packages"; p["warnings"].insert(0, {"level": "note", "text": "These were installed for something that is gone. If you use one of them yourself, mark it as “installed by you” instead."})
    if p["token"] in jobs.plans: jobs.plans[p["token"]]["public"] = p
    return p

def reason(pk, explicit):
    names(pk); return jobs.plan("reason", f"Mark {_few(pk)} as {'installed by you' if explicit else 'a dependency'}", [step("Mark", pacman("-D", "--asexplicit" if explicit else "--asdeps", "--", *pk), True)], [_item(p, "change") for p in pk], "Mark",
                                [("note", "Kept even when nothing needs it." if explicit else "Can be cleaned up as an orphan once nothing needs it.")])

def cache_dirs(): return [Path(p) for p in alpm.conf("CacheDir")]
def _where(): return [x for d in cache_dirs() if d.is_dir() for x in ("-c", str(d))]
def cache_info():
    files = [f for d in cache_dirs() if d.is_dir() for f in d.glob("*.pkg.tar*") if not f.name.endswith(".sig")]
    keep = settings()["keepVersions"]; prune = lambda *a: int(m[1]) if (m := re.search(r"(\d+) candidates", run(["paccache", "-d", *_where(), *a])[1])) else 0
    return {"count": len(files), "size": sum(f.stat().st_size for f in files), "old": prune(f"-k{keep}"), "gone": prune("-u", "-k0"), "keep": keep}
def clean_cache(mode="old"):
    keep = settings()["keepVersions"]
    how = {"old": (["-rk", str(keep)], f"Keep the newest {keep} versions of each package"), "gone": (["-ruk0"], "Remove files of packages that are not installed"), "all": (["-rk0"], "Remove every cached package file")}
    if mode not in how: raise Problem("Unknown choice")
    _, out, _ = run(["paccache", "-dv", *_where(), *[a.replace("r", "", 1) for a in how[mode][0][:1]], *how[mode][0][1:]] if mode != "gone" else ["paccache", "-dv", *_where(), "-uk0"])
    fs = [Path(l.strip()) for l in out.splitlines() if ".pkg.tar" in l and not l.strip().endswith(".sig")]; idx = {f.name: f for d in cache_dirs() if d.is_dir() for f in d.glob("*.pkg.tar*")}
    items = [_item(f.name, "delete", size=idx[f.name].stat().st_size) for f in fs if f.name in idx]
    if not items: raise Problem("There is nothing to clean")
    return jobs.plan("clean", "Clean the package cache", [step("Clean", ["/usr/bin/paccache", *_where(), *how[mode][0]], True)], items, "Clean", [("note", how[mode][1]), *([("warn", "Going back to an older version then needs a download.")] if mode == "all" else [])], facts=[["Space freed", size(sum(i["size"] for i in items))], ["Files", len(items)]])
def setup(what):
    if what == "flatpak":
        p = install(["flatpak"]); extra = [step("Add Flathub", ["/usr/bin/flatpak", "remote-add", "--if-not-exists", "flathub", "https://dl.flathub.org/repo/flathub.flatpakrepo"])]
        p["warnings"].append({"level": "note", "text": "Adds Flathub, the main Flatpak store. Log out and in once afterwards, so Flatpak apps appear in the launcher and dock."}); p["title"] = "Set up Flatpak"
    elif what in ("paru", "yay"): p = install([what]); extra = []; p["title"] = f"Install the AUR helper {what}"
    else: raise Problem("Unknown component")
    q = jobs.plans[p["token"]]; q["steps"] += extra; p["commands"] = [jobs.shown(s) for s in q["steps"]]; q["public"] = p
    return p
