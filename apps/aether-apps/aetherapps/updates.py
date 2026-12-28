"""Update checks. They use a private copy of the package lists, so checking can never cause a partial upgrade."""
import json, os, re, time
from pathlib import Path
from . import alpm
from .common import C_ENV, CACHE, CONF_ARGS, PACMAN_CONF, STATE, Problem, fetch, load, run, save, settings, which

DB, FILE = CACHE / "checkdb", STATE / "updates.json"
def newer(a, b): return int(run(["vercmp", a, b])[1] or 0) > 0

def _table():
    """Packages in the private lists."""
    conf = CACHE / "check.conf"; src = Path(PACMAN_CONF or "/etc/pacman.conf").read_text()
    conf.write_text(re.sub(r"(?m)^\s*#?\s*DBPath.*$", "", src).replace("[options]", f"[options]\nDBPath = {DB}/", 1)); out = {}
    for l in run(["expac", "--config", str(conf), "-S", "%r\t%n\t%v\t%k\t%m"])[1].splitlines():
        f = l.split("\t")
        if len(f) == 5: out.setdefault(f[1], {"repo": f[0], "version": f[2], "download": int(f[3]), "size": int(f[4])})
    return conf, out

def refresh():
    DB.mkdir(parents=True, exist_ok=True)
    if not (DB / "sync").is_dir():  # start from the lists already here: only what changed is downloaded
        import shutil; shutil.copytree(alpm.dbpath() / "sync", DB / "sync", ignore=shutil.ignore_patterns("*.part", "download-*"))
    local = DB / "local"; want = alpm.dbpath() / "local"
    if not local.is_symlink() or Path(os.readlink(local)) != want: local.unlink(missing_ok=True); local.symlink_to(want)
    if PACMAN_CONF:  # tests: a plain refresh of the private copy
        conf, _ = _table(); s, out, err = run(["fakeroot", "pacman", "--config", str(conf), "-Sy", "--disable-sandbox", "--logfile", "/dev/null"], 120)
        if s: raise Problem(err.strip()[-300:])
        return
    s, out, err = run(["checkupdates", "--nocolor"], 180, env={**C_ENV, "CHECKUPDATES_DB": str(DB)})
    if s not in (0, 2): raise Problem("Could not check for updates. " + (err.replace("==> ERROR: ", "").strip()[-200:] or "The servers did not answer."))

def preview():
    """The complete result of an upgrade, resolved by pacman itself against the private lists."""
    if not (DB / "sync").is_dir(): refresh()
    conf, table = _table(); s, out, err = run(["pacman", "--config", str(conf), "-Su", "--print", "--print-format", "%n\t%v\t%r\t%s"])
    if s: raise Problem("The update cannot be resolved: " + err.replace("error: ", "").strip()[-500:])
    return table, [l.split("\t") for l in out.splitlines() if l.count("\t") == 3], [("warn", l.replace("warning: ", "")) for l in err.splitlines() if l.startswith("warning:") and "ignoring" in l]

def advisories():
    """Arch Security Tracker: package -> its known, fixed vulnerabilities."""
    if not settings()["security"]: return {}
    try: data = json.loads(fetch("https://security.archlinux.org/issues/all.json", 12 * 3600))
    except (Problem, ValueError): return {}
    out = {}
    for a in data:
        if a.get("fixed"):
            for p in a.get("packages", []): out.setdefault(p, []).append(a)
    return out
def _security(name, old, new, adv):
    hit = [a for a in adv.get(name, []) if newer(a["fixed"], old) and not newer(a["fixed"], new)]
    if not hit: return None
    order = ["Critical", "High", "Medium", "Low", "Unknown"]; worst = min(hit, key=lambda a: order.index(a.get("severity", "Unknown")) if a.get("severity") in order else 9)
    return {"severity": worst.get("severity", "Unknown"), "kind": worst.get("type", ""), "id": worst["name"], "issues": sorted({i for a in hit for i in a.get("issues", [])})[:12], "url": "https://security.archlinux.org/" + worst["name"]}

def check():
    refresh(); _, table = _table(); loc = alpm.local(); adv = advisories(); repo, errors = [], []
    for n, p in loc.items():
        t = table.get(n)
        if t and t["version"] != p["version"] and newer(t["version"], p["version"]):
            repo.append({"name": n, "old": p["version"], "new": t["version"], "download": t["download"], "repo": t["repo"], "origin": "cachyos" if t["repo"].startswith("cachyos") else "arch", "desc": p["desc"], "url": p["url"],
                         "critical": (alpm.critical(n) or ("", ""))[1], "security": _security(n, p["version"], t["version"], adv)})
    apps = set(alpm.desktops().values()); [x.update(app=x["name"] in apps) for x in repo]
    aur, flat = [], []
    if settings()["aur"]["enabled"]:
        try:
            from . import aur as A; aur = A.updates()
        except Problem as e: errors.append(f"AUR: {e}")
    if which("flatpak"):
        try:
            from . import flatpaks; flat = flatpaks.updates()
        except Problem as e: errors.append(f"Flatpak: {e}")
    out = {"time": time.time(), "repo": sorted(repo, key=lambda x: (not x["security"], not x["app"], x["name"])), "aur": aur, "flatpak": flat, "errors": errors}
    save(FILE, out); return state()

def state():
    s = load(FILE, {"time": 0, "repo": [], "aur": [], "flatpak": [], "errors": []}); loc = alpm.local()  # forget what was updated since
    for k in ("repo", "aur"): s[k] = [x for x in s[k] if x["name"] in loc and loc[x["name"]]["version"] == x["old"]]
    s["download"] = sum(x["download"] for x in s["repo"]); s["security"] = sum(bool(x["security"]) for x in s["repo"]); s["restart"] = restart(); return s

def restart():
    """Why a restart is needed, or an empty string."""
    if not Path(f"/usr/lib/modules/{os.uname().release}").exists(): return "The running kernel was replaced by a newer one."
    boot = next((int(l.split()[1]) for l in open("/proc/stat") if l.startswith("btime")), 0); loc = alpm.local()
    late = [n for n in ("systemd", "glibc", "nvidia-utils", "mesa", "hyprland", "linux-firmware", "amd-ucode", "dbus-broker") if n in loc and loc[n]["installed"] > boot]
    return f"{', '.join(late)} changed since the computer started." if late else ""

def news():
    if not settings()["news"]: return []
    import email.utils, xml.etree.ElementTree as ET
    try: root = ET.fromstring(fetch("https://archlinux.org/feeds/news/", 6 * 3600))
    except (Problem, ET.ParseError): return []
    out = []
    for i in root.iter("item"):
        t = email.utils.parsedate_to_datetime(i.findtext("pubDate")).timestamp()
        if time.time() - t < 21 * 86400: out.append({"title": i.findtext("title"), "link": i.findtext("link"), "date": time.strftime("%-d %B", time.localtime(t))})
    return out

def changelog(name):
    from .common import names
    names([name]); s, out, _ = run(["pacman", *CONF_ARGS, "-Qc", name]); p = alpm.local().get(name, {}); base = name; o = alpm.origin(name)
    links = [["Project", p.get("url", "")]] if p.get("url") else []
    if o in ("arch", "cachyos"): links.append(["Packaging history", f"https://gitlab.archlinux.org/archlinux/packaging/packages/{base}/-/commits/main"])
    return {"text": out if not s and len(out) > 20 else "", "links": links}

def background():
    """Called by the timer: check once, tell you if there is something new, exit."""
    from .jobs import notify
    before = state(); s = settings(); old = {x["name"] for k in ("repo", "aur", "flatpak") for x in before[k]}; sec_old = {x["name"] for x in before["repo"] if x["security"]}
    now = check(); new = {x["name"] for k in ("repo", "aur", "flatpak") for x in now[k]}; sec = [x for x in now["repo"] if x["security"] and x["name"] not in sec_old]
    if sec and s["notify"]["security"]: notify("Security updates", ", ".join(f"{x['name']} ({x['security']['severity'].lower()})" for x in sec[:5]), "security-high")
    elif new and s["notify"]["updates"] and (s["notifyEvery"] == "always" or new - old): notify(f"{len(new)} update{'s' * (len(new) != 1)} available", "Open Applications to review them")
