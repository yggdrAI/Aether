"""Troubleshooting. Every check only reads; every fix is a plan you approve."""
import json, os, re, time
from pathlib import Path
from . import alpm, apps, entries, flatpaks, jobs, updates
from .common import CONF_ARGS, HOME, Problem, names, run, size, which
from .jobs import pacman, step

def _r(key, title, state, text, items=(), fix="", label=""): return {"key": key, "title": title, "state": state, "text": text, "items": list(items)[:200], "fix": fix, "fixLabel": label}
def _pacmans(): return [p.parent.name for p in Path("/proc").glob("[0-9]*/comm") if _comm(p) in ("pacman", "paru", "yay", "pamac", "makepkg", "octopi")]
def _comm(p):
    try: return p.read_text().strip()
    except OSError: return ""
def lock():
    l = alpm.lock()
    if not l.exists(): return _r("lock", "Package database", "ok", "Not locked")
    if _pacmans() or jobs.busy(): return _r("lock", "Package database", "ok", "In use by a running package manager")
    return _r("lock", "Package database", "bad", "Locked, but no package manager is running. One probably stopped unexpectedly.", [str(l)], "lock", "Remove the lock")
def deps():
    s, out, err = run(pacman("-Dk")); bad = [l.replace("error: ", "").replace("warning: ", "") for l in (out + err).splitlines() if "missing" in l or "conflict" in l or "requires" in l]
    clash = [b for b in bad if "conflict" in b]
    return _r("deps", "Dependencies and conflicts", "bad" if bad else "ok", (f"{len(bad)} problem{'s' * (len(bad) != 1)}" + (f", {len(clash)} of them conflicts" if clash else "")) if bad else "Every dependency is installed and nothing conflicts", bad, "deps" if bad and len(clash) < len(bad) else "", "Install what is missing")
def files():
    """Missing files. pacman lists files only root may read as missing, so those are set aside."""
    s, out, err = run(pacman("-Qk"), 120); lost, hidden = {}, 0
    for l in (err + out).splitlines():
        m = re.match(r"(?:warning: )?(\S+?): (/.+) \((.+)\)$", l)
        if m:
            if "ermission" in m[3] or not _visible(m[2]): hidden += 1
            else: lost.setdefault(m[1], []).append(m[2])
    items = [f"{n}: {', '.join(f[:4])}" + (f" and {len(f) - 4} more" if len(f) > 4 else "") for n, f in lost.items()]
    return {**_r("files", "Installed files", "bad" if lost else "ok", f"{len(lost)} package{'s' * (len(lost) != 1)} with missing files" if lost else "All package files are in place" + (f" ({hidden} need administrator rights to check)" if hidden else ""), items, "files" if lost else "", "Reinstall them"), "names": list(lost)}
def _visible(p):
    d = Path(p).parent
    while not d.exists() and d != d.parent:
        if not os.access(d.parent, os.X_OK): return False
        d = d.parent
    return os.access(d, os.X_OK | os.R_OK)
def launchers():
    bad = []; own = alpm.desktops()
    for i, found in entries.scan().items():
        p, kind = found[0]
        try:
            e = entries.Entry(p.read_text(errors="replace")); f = e.all()
            if f.get("Type", "Application") != "Application" or f.get("Hidden") == "true" or f.get("NoDisplay") == "true": continue
            prog = entries.program(e)
        except (OSError, Problem) as x: bad.append({"id": i, "text": str(x), "path": str(p)}); continue
        if f.get("TryExec") and not which(f["TryExec"]) and not Path(f["TryExec"]).exists(): continue  # hidden on purpose by its package
        if prog and not (Path(prog).is_file() if prog.startswith("/") else which(prog)): bad.append({"id": i, "text": f"starts “{prog}”, which is not installed", "path": str(p)})
        elif (errs := entries.check(e, i)[0]): bad.append({"id": i, "text": errs[0], "path": str(p)})
    return _r("launchers", "Application launchers", "warn" if bad else "ok", f"{len(bad)} launcher{'s' * (len(bad) != 1)} with a problem" if bad else "Every launcher is valid and starts an installed program", [f"{b['id']}: {b['text']}  ({b['path'].replace(str(HOME), '~')})" for b in bad], "launchers" if any(b["path"].startswith(str(HOME)) or alpm.desktops().get(b["path"]) is None for b in bad) else "", "Hide them from the launcher")
def noentry():
    """Packages you installed with programs but no launcher. Normal for command line tools."""
    have = set(alpm.desktops().values()); out = [n for n, p in alpm.local().items() if p["explicit"] and n not in have and any(alpm.bare(d) in ("gtk3", "gtk4", "qt6-base", "qt5-base", "sdl2-compat", "electron") for d in p["depends"]) and any(f.startswith("/usr/bin/") and not f.endswith("/") for f in alpm.files(n)[0])]
    return _r("noentry", "Missing launchers", "note" if out else "ok", f"{len(out)} graphical package{'s have' if len(out) != 1 else ' has'} no launcher. Create one with New shortcut if you miss it." if out else "Every graphical app you installed has a launcher", out)
def crashes():
    s, out, _ = run(["coredumpctl", "list", "--json=short", "-S", "-7days", "--no-pager"], 30)
    try: rows = json.loads(out) if out.strip() else []
    except ValueError: rows = []
    count = {}
    for r in rows: e = r.get("exe") or "?"; c = count.setdefault(e, [0, 0]); c[0] += 1; c[1] = max(c[1], r.get("time", 0) / 1e6)
    return _r("crashes", "Crashes this week", "warn" if count else "ok", f"{len(rows)} crash{'es' * (len(rows) != 1)} in {len(count)} program{'s' * (len(count) != 1)}" if count else "None recorded", [f"{e}: {n}×, last {time.strftime('%a %H:%M', time.localtime(t))}" for e, (n, t) in sorted(count.items(), key=lambda x: -x[1][0])])
def units():
    bad = []
    for scope, name in ((["--user"], "yours"), ([], "system")):
        for l in run(["systemctl", *scope, "--failed", "--plain", "--no-legend", "--no-pager"])[1].splitlines(): bad.append(f"{l.split()[0]} ({name}): {' '.join(l.split()[4:])}")
    return _r("units", "Services", "warn" if bad else "ok", f"{len(bad)} failed" if bad else "None failed", bad)
def pacnew():
    s, out, _ = run(["pacdiff", "-o"]); f = [l for l in out.splitlines() if l.startswith("/")]
    return _r("pacnew", "New configuration files", "note" if f else "ok", f"{len(f)} updated default{'s' * (len(f) != 1)} waiting to be compared with yours. Run “sudo pacdiff” in a terminal to merge them." if f else "Nothing waiting to be merged", f)
def orphan():
    o = alpm.orphans(); return _r("orphans", "Orphaned packages", "note" if o else "ok", f"{len(o)} no longer needed by anything ({size(sum(alpm.local()[n]['size'] for n in o if n in alpm.local()))})" if o else "None", o, "orphans" if o else "", "Review and remove")
def installs():
    f = [j for j in jobs.record() if j["state"] == "failed" and time.time() - j["finished"] < 14 * 86400]
    return _r("installs", "Failed operations", "warn" if f else "ok", f"{len(f)} in the last two weeks. Details are in Activity." if f else "None in the last two weeks", [f"{j['title']}: {j['error']}" + (f"  →  {j['hint']}" if j["hint"] else "") for j in f])
def flat():
    if not flatpaks.there(): return _r("flatpak", "Flatpak", "off", "Not installed")
    bad = []; rem = {r["name"] for r in flatpaks.remotes()}; have = {f"{r['id']}/{r['branch']}" for r in flatpaks.listing(True)}
    for a in flatpaks.listing():
        rt = a["runtime"].split("/")
        if len(rt) == 3 and f"{rt[0]}/{rt[2]}" not in have: bad.append(f"{a['name'] or a['id']}: its runtime {rt[0]} is missing")
        if a["origin"] not in rem: bad.append(f"{a['name'] or a['id']}: its source {a['origin']} was removed, so it gets no updates")
    return _r("flatpak", "Flatpak", "bad" if bad else "ok", f"{len(bad)} problem{'s' * (len(bad) != 1)}" if bad else "Apps, runtimes and sources fit together", bad, "flatpak" if bad else "", "Repair")
def state():
    p = alpm.pending(); return _r("partial", "Package lists", "warn" if p else "ok", f"{len(p)} packages are behind the synced lists, for example after “pacman -Sy”. Update the system before installing anything." if p else "Installed packages match the package lists", p, "upgrade" if p else "", "Update the system")
CHECKS = [lock, state, deps, files, launchers, noentry, orphan, pacnew, units, crashes, installs, flat]
def check():
    out = []
    for f in CHECKS:
        try: out.append(f())
        except Problem as e: out.append(_r(f.__name__, f.__name__.capitalize(), "warn", f"Could not be checked: {e}"))
    return out

def fix(key):
    if key == "lock":
        l = alpm.lock()
        def verify():
            if not l.exists(): raise Problem("The lock is already gone")
            if _pacmans(): raise Problem("A package manager is running now, so the lock is needed")
        verify(); p = jobs.plan("repair", "Remove the package database lock", [step("Remove", ["/usr/bin/rm", "--", str(l)], True)], [{"name": str(l), "action": "delete", "old": "", "new": "", "size": 0, "download": 0, "note": "", "critical": "", "origin": ""}], "Remove", [("warn", "Only right when no package manager is running. None was found just now, and this is checked again before it is removed.")], verify=verify, danger=True)
        jobs.plans[p["token"]]["steps"][0]["nolock"] = True; return p
    if key == "deps":
        need = sorted({alpm.bare(m[1]) for l in deps()["items"] if (m := re.search(r"missing '?([^' ]+)'? dependency", l))})
        from . import packages
        return packages.install([n for n in need if n in alpm.sync()] or need, asdeps=True)
    if key == "files":
        from . import packages
        n = [x for x in files()["names"] if x in alpm.sync()]; return packages.install(n, reinstall=True)
    if key == "orphans":
        from . import packages; return packages.orphans()
    if key == "upgrade":
        from . import packages; return packages.upgrade()
    if key == "flatpak": return flatpaks.repair()
    raise Problem("There is no automatic fix for this")
def fix_launchers():
    from . import custom
    done = []
    for l in launchers()["items"]: i = l.split(": ")[0]; custom.launcher_edit("list", i, name="hidden", on=True); custom.launcher_edit("list", i, name="unsearchable", on=True); done.append(i)
    return done

def verify(name):
    """Checksums of one package's files."""
    names([name]); s, out, err = run(pacman("-Qkk", name), 120); rows = []
    for l in (err + out).splitlines():
        m = re.match(r"(?:warning: |backup file: )*(\S+?): (/.+) \((.+)\)$", l)
        if m and "ermission" not in m[3]: rows.append({"path": m[2], "text": m[3], "config": "backup file" in l})
    return {"name": name, "files": rows, "summary": (out.strip().split("\n") or [""])[-1]}
def app(i):
    """Diagnose one application: its launcher, libraries, crashes and recent messages."""
    a = apps.find(i)
    if not a: raise Problem("This application is no longer installed")
    out = []; e = entries.read(i); prog = entries.program(entries.Entry(e["text"])) if e["fields"]["Exec"] else ""; path = prog if prog.startswith("/") else which(prog)
    out.append(_r("entry", "Launcher", "bad" if e["errors"] else "warn" if e["warnings"] else "ok", "Valid" if not e["errors"] + e["warnings"] else "Has problems", e["errors"] + e["warnings"]))
    if path and Path(path).exists():
        real = os.path.realpath(path); head = open(real, "rb").read(4) if os.access(real, os.R_OK) else b""
        if head == b"\x7fELF" and a["source"] != "appimage":  # read the needed libraries without running the program
            need = re.findall(r"NEEDED\s+(\S+)", run(["objdump", "-p", real])[1]) if which("objdump") else []; have = {l.split()[0] for l in run(["ldconfig", "-p"])[1].splitlines() if "=>" in l}; near = {f.name for d in {Path(real).parent, *(p for p in [Path("/usr/lib") / a["pkg"], Path("/usr/lib") / Path(real).name] if p.is_dir())} for f in d.glob("*.so*")}
            lost = [n for n in need if n not in have and n not in near and not (Path(real).parent / n).exists()]; out.append(_r("libs", "Libraries", "warn" if lost else "ok", f"{len(lost)} not found in the usual places" if lost else f"All {len(need)} libraries are installed", lost))
        else: out.append(_r("libs", "Program", "ok", f"{path} is installed"))
    elif prog: out.append(_r("libs", "Program", "bad", f"“{prog}” is not installed"))
    if a["pkg"]:
        v = verify(a["pkg"]); bad = [f for f in v["files"] if not f["config"]]; out.append(_r("integrity", "Package files", "bad" if bad else "ok", f"{len(bad)} changed or missing" if bad else "Match what the package installed", [f"{f['path']}: {f['text']}" for f in bad], "reinstall" if bad else "", "Reinstall"))
    base = Path(prog).name or i; s, t, _ = run(["coredumpctl", "list", "--json=short", "-S", "-14days", "--no-pager"], 30)
    try: c = [r for r in json.loads(t or "[]") if base in (r.get("exe") or "") or a["pkg"] and f"/{a['pkg']}/" in (r.get("exe") or "")]
    except ValueError: c = []
    out.append(_r("crash", "Crashes", "warn" if c else "ok", f"{len(c)} in two weeks" if c else "None in two weeks", [f"{time.strftime('%d %b %H:%M', time.localtime(r['time'] / 1e6))}  signal {r.get('sig')}" for r in c[::-1]]))
    esc = i.replace("-", r"\x2d"); log = [l for l in run(["journalctl", "--user", "-S", "-2days", "--no-pager", "-o", "short-iso", "-n", "150", *[f"--user-unit={u}" for u in (f"app-*{esc}*", f"app-*{i}*")]], 30)[1].splitlines() if not l.startswith("--")]
    return {"checks": out, "log": log[-150:]}
