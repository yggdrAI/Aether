"""Read-only view of pacman: installed packages, repositories and how they depend on each other."""
import os, re, time
from pathlib import Path
from .common import CONF_ARGS, Problem, cached, run, names, CACHE, load, save

def conf(*args):
    return cached(("conf", args), _mt("/etc/pacman.conf"), lambda: run(["pacman-conf", *CONF_ARGS, *args])[1].split("\n")[:-1])
def _mt(p):
    try: return os.stat(p).st_mtime_ns
    except OSError: return 0
def dbpath(): return Path((conf("DBPath") or ["/var/lib/pacman/"])[0])
def stamp(): return _mt(dbpath() / "local")
def lock(): return dbpath() / "db.lck"

LISTS = {"DEPENDS", "OPTDEPENDS", "PROVIDES", "CONFLICTS", "REPLACES", "LICENSE", "GROUPS", "VALIDATION", "XDATA"}
def _desc(text):
    d = {}
    for block in text.split("\n\n"):
        k, _, v = block.strip().partition("\n")
        k = k.strip("%"); d[k] = v.split("\n") if k in LISTS else v
    return d

def _read():
    out = {}
    for p in (dbpath() / "local").iterdir():
        try: d = _desc((p / "desc").read_text(errors="replace"))
        except (NotADirectoryError, FileNotFoundError): continue
        if "NAME" not in d: continue
        out[d["NAME"]] = {"name": d["NAME"], "version": d.get("VERSION", ""), "desc": d.get("DESC", ""), "url": d.get("URL", ""), "size": int(d.get("SIZE") or 0),
            "installed": int(d.get("INSTALLDATE") or 0), "built": int(d.get("BUILDDATE") or 0), "explicit": d.get("REASON", "0") != "1", "packager": d.get("PACKAGER", ""),
            "licence": d.get("LICENSE", []), "depends": d.get("DEPENDS", []), "optdepends": d.get("OPTDEPENDS", []), "provides": d.get("PROVIDES", []),
            "conflicts": d.get("CONFLICTS", []), "groups": d.get("GROUPS", []), "signed": "pgp" in d.get("VALIDATION", []), "dir": p.name}
    return out
def local(): return cached("local", stamp(), _read)

def _sync():
    out = {}
    for line in run(["expac", *CONF_ARGS, "-S", "%r\t%n\t%v\t%k\t%m\t%d"])[1].splitlines():
        f = line.split("\t", 5)
        if len(f) == 6 and f[1] not in out: out[f[1]] = {"repo": f[0], "name": f[1], "version": f[2], "download": int(f[3]), "size": int(f[4]), "desc": f[5]}
    return out
def sync():  # the first repository listed in pacman.conf wins, as in pacman itself
    d = dbpath() / "sync"
    return cached("sync", (_mt(d), *(f.stat().st_mtime_ns for f in sorted(d.glob("*.db")))), _sync)

def repo(name): s = sync().get(name); return s["repo"] if s else ""
def origin(name):
    r = repo(name)
    return "aur" if not r else "cachyos" if r.startswith("cachyos") else "arch" if r in ("core", "extra", "multilib") else "other"

bare = lambda dep: re.split(r"[<>=:]", dep, maxsplit=1)[0]
def _providers():
    out = {}
    for n, p in local().items():
        for x in {n, *map(bare, p["provides"])}: out.setdefault(x, []).append(n)
    return out
def providers(): return cached("providers", stamp(), _providers)
def _reverse():
    need, opt, prov = {}, {}, providers()
    for n, p in local().items():
        for key, into in (("depends", need), ("optdepends", opt)):
            for d in p[key]:
                for owner in prov.get(bare(d), []):
                    if owner != n: into.setdefault(owner, set()).add(n)
    return need, opt
def reverse(): return cached("reverse", stamp(), _reverse)
def orphans(): return cached("orphans", stamp(), lambda: run(["pacman", *CONF_ARGS, "-Qdtq"])[1].split())
def foreign(): s = sync(); return [n for n in local() if n not in s]

def closure(name):
    seen, todo, prov, loc = set(), [name], providers(), local()
    while todo:
        n = todo.pop()
        if n in seen or n not in loc: continue
        seen.add(n)
        for d in loc[n]["depends"]: todo += prov.get(bare(d), [])
    return seen
def base(): return cached("base", stamp(), lambda: closure("base") | {"pacman", "glibc", "sudo", "cachyos-keyring", "archlinux-keyring", *conf("HoldPkg")})

# Why a package matters. "refuse" is never removed from here; "danger" needs the name typed.
RULES = [
    ("refuse", "Boot", r"limine.*|grub|refind|systemd-boot.*|mkinitcpio.*|dracut|efibootmgr|cryptsetup|btrfs-progs"),
    ("danger", "Kernel", r"linux(-(cachyos|lts|zen|hardened|firmware|rt)[a-z0-9-]*)?|(amd|intel)-ucode"),
    ("danger", "Graphics driver", r"(lib32-)?(nvidia.*|mesa|libglvnd|libdrm|vulkan-(radeon|intel|nouveau|icd-loader|mesa-.*)|egl-(wayland|gbm|x11).*|xf86-video-.*|linux-cachyos.*nvidia.*)"),
    ("danger", "Desktop", r"hypr.*|quickshell|noctalia|uwsm|aquamarine|xdg-desktop-portal.*|xorg-xwayland|qt6-(base|declarative|wayland|svg|5compat|shadertools)|layer-shell-qt|sddm.*|greetd.*|plasma-login-manager|ly|lightdm.*|cosmic-greeter|inter-font|ttf-material-symbols.*|expac|pacman-contrib|python"),
    ("danger", "System service", r"networkmanager|iwd|wpa_supplicant|bluez|pipewire.*|wireplumber|polkit|snapper|snap-pac|power-profiles-daemon|cachyos-(settings|hooks|mirrorlist|v[34]-mirrorlist)|paru|yay|dbus.*"),
]
RULES = [(a, b, re.compile(c)) for a, b, c in RULES]
def critical(name):
    """(level, reason) for packages the system needs, or None."""
    for level, why, rx in RULES:
        if rx.fullmatch(name): return level, why
    return ("refuse", "Base system") if name in base() else None

def files(name):
    p = local().get(name)
    if not p: raise Problem(f"{name} is not installed")
    try: text = (dbpath() / "local" / p["dir"] / "files").read_text(errors="replace")
    except FileNotFoundError: return [], []
    body, _, back = text.partition("%BACKUP%")
    return ["/" + l for l in body.split("\n")[1:] if l and not l.startswith("%")], ["/" + l.split("\t")[0] for l in back.strip().split("\n") if l]

def owner(path):
    s, out, err = run(["pacman", *CONF_ARGS, "-Qo", "--", path])
    if s: raise Problem(err.replace("error: ", "").strip() or "No package owns this file")
    m = re.search(r"is owned by (\S+) (\S+)", out)
    return {"path": path, "name": m[1], "version": m[2]}

def _desktops():
    got = load(CACHE / "desktops.json", {})
    if got.get("stamp") == [str(dbpath()), stamp()]: return got["map"]
    out = {}
    for n, p in local().items():
        try: text = (dbpath() / "local" / p["dir"] / "files").read_text(errors="replace")
        except FileNotFoundError: continue
        if "usr/share/applications/" in text:
            for l in text.split("\n"):
                if l.startswith("usr/share/applications/") and l.endswith(".desktop"): out["/" + l] = n
    save(CACHE / "desktops.json", {"stamp": [str(dbpath()), stamp()], "map": out})
    return out
def desktops(): return cached("desktops", stamp(), _desktops)

LINE = re.compile(r"^\[(\S+?)\] \[(\w+)\] (installed|upgraded|removed|reinstalled|downgraded|warning:|transaction (?:started|completed|failed|interrupted)|Running|error:) ?(.*)$")
def _log():
    path = (conf("LogFile") or ["/var/log/pacman.log"])[0]; out = []
    try: lines = open(path, errors="replace")
    except OSError: return []
    with lines:
        for l in lines:
            m = LINE.match(l.rstrip("\n"))
            if not m: continue
            try: t = time.mktime(time.strptime(m[1][:19], "%Y-%m-%dT%H:%M:%S"))
            except ValueError: continue
            a, rest = m[3], m[4]
            if a in ("installed", "removed", "reinstalled", "upgraded", "downgraded"):
                n, _, v = rest.partition(" "); v = v.strip("()"); old, _, new = v.partition(" -> ")
                out.append({"time": t, "action": a, "name": n, "old": old if new or a == "removed" else "", "new": new or ("" if a == "removed" else old)})
            elif a.startswith("transaction") and a.split()[1] in ("failed", "interrupted"): out.append({"time": t, "action": "failed", "name": "Transaction " + a.split()[1], "old": "", "new": ""})
            elif a == "Running": out.append({"time": t, "action": "command", "name": rest.strip("'"), "old": "", "new": ""})
            elif a == "error:": out.append({"time": t, "action": "failed", "name": rest, "old": "", "new": ""})
    return out
def log(): return cached("log", _mt((conf("LogFile") or ["/var/log/pacman.log"])[0]), _log)
def firsts():
    def make():
        out = {}
        for e in log():
            if e["action"] == "installed": out[e["name"]] = e["time"]
        return out
    return cached("firsts", _mt((conf("LogFile") or ["/var/log/pacman.log"])[0]), make)

def brief(p, orph, rev):
    n = p["name"]; c = critical(n)
    return {"name": n, "version": p["version"], "desc": p["desc"], "size": p["size"], "installed": p["installed"], "explicit": p["explicit"], "repo": repo(n) or "foreign", "origin": origin(n),
            "orphan": n in orph, "critical": c[1] if c else "", "needed": len(rev.get(n, ()))}
def packages():
    orph, rev = set(orphans()), reverse()[0]
    return [brief(p, orph, rev) for p in sorted(local().values(), key=lambda p: p["name"])]

def package(name):
    """Everything about one package, installed or not."""
    names([name]); p, s = local().get(name), sync().get(name)
    if not p:
        if not s: raise Problem(f"{name} is not in the repositories")
        _, out, _ = run(["expac", *CONF_ARGS, "-S", "-l", "\x1f", "%n\x1e%u\x1e%L\x1e%D\x1e%O\x1e%p\x1e%b", s["repo"] + "/" + name])
        f = (out.split("\n")[0].split("\x1e") + [""] * 7)[:7]; sp = lambda v: [x for x in v.split("\x1f") if x and x != "None"]
        return {**s, "isInstalled": False, "url": f[1], "licence": sp(f[2]), "depends": sp(f[3]), "optdepends": sp(f[4]), "packager": f[5], "origin": origin(name), "requiredBy": [], "optionalFor": [], "critical": ""}
    need, opt = reverse(); c = critical(name); prov = providers()
    return {**{k: v for k, v in p.items() if k != "dir"}, "isInstalled": True, "repo": s["repo"] if s else "foreign", "origin": origin(name), "available": s["version"] if s else "", "download": s["download"] if s else 0,
            "first": firsts().get(name, 0), "requiredBy": sorted(need.get(name, ())), "optionalFor": sorted(opt.get(name, ())), "critical": c[1] if c else "", "level": c[0] if c else "", "orphan": name in orphans(),
            "resolved": {d: (prov.get(bare(d)) or [""])[0] for d in p["depends"]}, "history": [e for e in log() if e["name"] == name][-30:][::-1], "backup": files(name)[1]}

def tree(name, back=False):
    names([name]); s, out, err = run(["pactree", *CONF_ARGS, "-d", "3", *(["-r"] if back else []), name])
    if s: raise Problem(err.strip() or "No information")
    return out

def search(q, limit=200):
    q = q.strip().lower(); words = q.split(); loc = local(); hits = []
    if not words: return []
    for n, s in sync().items():
        low = n.lower(); d = s["desc"].lower()
        if all(w in low or w in d for w in words):
            hits.append((0 if low == q else 1 if low.startswith(q) else 2 if q in low else 3, len(n), n))
    return [{**sync()[n], "origin": origin(n), "isInstalled": n in loc, "installedVersion": loc[n]["version"] if n in loc else ""} for _, _, n in sorted(hits)[:limit]]

def repos():
    out, counts = [], {}
    for s in sync().values(): counts[s["repo"]] = counts.get(s["repo"], 0) + 1
    for r in conf("--repo-list"):
        db = dbpath() / "sync" / (r + ".db"); servers = [l.split("=", 1)[1].strip() for l in conf("--repo", r) if l.startswith("Server")]
        out.append({"name": r, "packages": counts.get(r, 0), "synced": db.stat().st_mtime if db.exists() else 0, "servers": len(servers), "server": servers[0] if servers else "",
                    "origin": "cachyos" if r.startswith("cachyos") else "arch" if r in ("core", "extra", "multilib") else "other"})
    return out
def pending():
    """Installed packages older than the synced databases: installing now would be a partial upgrade."""
    return cached("pending", (stamp(), _mt(dbpath() / "sync")), lambda: [l.split()[0] for l in run(["pacman", *CONF_ARGS, "-Qu"])[1].splitlines() if l and "[ignored]" not in l])
