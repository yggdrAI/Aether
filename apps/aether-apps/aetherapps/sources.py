"""Repositories and download settings in pacman.conf. The new file is validated, shown as a diff, and the old one kept."""
import difflib, re, time
from pathlib import Path
from . import alpm, jobs
from .common import CACHE, PACMAN_CONF, Problem, run, write
CONF = Path(PACMAN_CONF or "/etc/pacman.conf")
def _sections():
    out = []; 
    for l in CONF.read_text().split("\n"):
        if (m := re.match(r"^(#?)\s*\[([\w.@+-]+)\]\s*$", l)) and m[2] not in ("options", "repo-name", "custom") and not m[2].endswith("-testing"): out.append([m[2], not m[1]])
    return out
def listing():
    on = {r["name"]: r for r in alpm.repos()}
    return {"repos": [{**on.get(n, {"name": n, "packages": 0, "synced": 0, "servers": 0, "server": "", "origin": "cachyos" if n.startswith("cachyos") else "arch" if n in ("core", "extra", "multilib") else "other"}), "on": e} for n, e in dict.fromkeys(map(tuple, _sections()))], "parallel": int((alpm.conf("ParallelDownloads") or ["1"])[0] or 1), "ignored": alpm.conf("IgnorePkg")}
def _plan(new, title, warnings, phrase="", extra=()):
    old = CONF.read_text()
    if new == old: raise Problem("Nothing to change")
    p = CACHE / "pacman.conf.new"; write(p, new); s, out, err = run(["pacman-conf", "--config", str(p)])
    if s or "error" in err.lower(): raise Problem("The new configuration is not valid: " + err.strip()[-200:])
    diff = "\n".join(difflib.unified_diff(old.split("\n"), new.split("\n"), "now", "after", lineterm="", n=2))
    def verify():
        if CONF.read_text() != old or p.read_text() != new: raise Problem("pacman.conf changed since you reviewed this. Try again.")
    return jobs.plan("source", title, [jobs.step("Save pacman.conf", ["/usr/bin/install", "-m644", "-b", f"--suffix=.aether-{time.strftime('%Y%m%d-%H%M%S')}", str(p), str(CONF)], True)], [], "Save", [*warnings, ("note", "The current file is kept next to it with a .aether- date ending.")], phrase=phrase, extra={"diff": diff}, verify=verify, danger=bool(phrase))
def toggle(name, on):
    lines, inside = CONF.read_text().split("\n"), False
    if name not in [n for n, _ in _sections()]: raise Problem("Unknown repository")
    if not on and name in ("core", "extra", "cachyos"): raise Problem(f"{name} is needed by this system and cannot be switched off here")
    for i, l in enumerate(lines):
        if m := re.match(r"^#?\s*\[([\w.@+-]+)\]\s*$", l): inside = m[1] == name; lines[i] = (l.lstrip("# ") if on else "#" + l) if inside and l.startswith("#") == on else l; continue
        if inside and (m := re.match(r"^#?\s*(Include|Server|SigLevel|Usage)\s*=", l)): lines[i] = l.lstrip("# ") if on else l if l.startswith("#") else "#" + l
        elif inside and not l.strip(): inside = False
    w = [("warn", "Run a full system update afterwards, so the package lists match.")]
    if not on: w.insert(0, ("danger", f"Packages from {name} stop getting updates, and the CachyOS builds may be replaced by others."))
    return _plan("\n".join(lines), f"Switch {name} {'on' if on else 'off'}", w, "" if on else name)
def add(name, server):
    if not re.fullmatch(r"[A-Za-z0-9][\w.@+-]*", name) or name in [n for n, _ in _sections()] + ["options"]: raise Problem("Enter a new repository name")
    if not re.fullmatch(r"https://[\w./$:~+-]+", server): raise Problem("Enter an https:// address")
    return _plan(CONF.read_text().rstrip("\n") + f"\n\n[{name}]\nServer = {server}\n", f"Add the repository {name}", [("danger", "Packages are installed as administrator, so whoever runs this repository gets full control of your computer. Add it only if you trust them."), ("note", "Its packages must be signed with a key you have imported (pacman-key)."), ("warn", "Run a full system update afterwards.")], name)
def remove(name):
    if name in ("core", "extra", "multilib") or name.startswith("cachyos"): raise Problem("This repository is part of the system")
    t = CONF.read_text(); new = re.sub(rf"(?ms)^#?\[{re.escape(name)}\]\n.*?(?=^#?\[|\Z)", "", t); return _plan(new, f"Remove the repository {name}", [("warn", "Installed packages from it stay, without updates.")], name)
def parallel(n):
    n = int(n)
    if not 1 <= n <= 20: raise Problem("Choose between 1 and 20")
    t = CONF.read_text(); new = re.sub(r"(?m)^#?\s*ParallelDownloads.*$", f"ParallelDownloads = {n}", t, count=1); return _plan(new if "ParallelDownloads" in t else t.replace("[options]", f"[options]\nParallelDownloads = {n}", 1), f"Download {n} packages at once", [])
def mirrors():
    return jobs.plan("source", "Find the fastest servers", [jobs.step("Test servers", ["/usr/bin/cachyos-rate-mirrors"], True)], [], "Start", [("note", "CachyOS's own tool. It tests download servers for a few minutes and rewrites the mirror lists, keeping a backup.")])
