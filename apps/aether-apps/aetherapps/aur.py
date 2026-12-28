"""AUR. Recipes are downloaded and shown first; nothing in them runs before you approve that exact version."""
import json, re, time, urllib.parse
from pathlib import Path
from . import alpm, jobs
from .common import CACHE, C_ENV, Problem, fetch, load, names, run, save, settings, size, which
from .jobs import pacman, step

RPC, DIR, OUT = "https://aur.archlinux.org/rpc/v5/", CACHE / "aur", CACHE / "aur-packages"
def _on():
    if not settings()["aur"]["enabled"]: raise Problem("The AUR is turned off in Settings")
def helper():
    want = settings()["aur"]["helper"]
    return "" if want == "none" else next((h for h in (["paru", "yay"] if want == "auto" else [want]) if which(h)), "")
def _shape(r):
    loc = alpm.local().get(r["Name"])
    return {"name": r["Name"], "base": r.get("PackageBase", r["Name"]), "version": r["Version"], "desc": r.get("Description") or "", "url": r.get("URL") or "", "votes": r.get("NumVotes", 0), "popularity": round(r.get("Popularity", 0), 2),
            "maintainer": r.get("Maintainer") or "", "outdated": r.get("OutOfDate") or 0, "modified": r.get("LastModified", 0), "submitted": r.get("FirstSubmitted", 0), "origin": "aur", "isInstalled": bool(loc), "installedVersion": loc["version"] if loc else "",
            "depends": r.get("Depends", []), "makedepends": r.get("MakeDepends", []), "optdepends": r.get("OptDepends", []), "conflicts": r.get("Conflicts", []), "licence": r.get("License", []), "page": "https://aur.archlinux.org/packages/" + r["Name"]}
def _rpc(path, age=300):
    d = json.loads(fetch(RPC + path, age))
    if d.get("type") == "error": raise Problem({"Too many package results.": "Too many results. Type more of the name.", "Query arg too small.": "Type at least two letters."}.get(d.get("error"), d.get("error") or "The AUR refused the request"))
    return d["results"]
def search(q):
    _on(); q = q.strip()
    if len(q) < 2: return []
    first, *rest = sorted(q.lower().split(), key=len, reverse=True)
    r = [x for x in _rpc("search/" + urllib.parse.quote(first, safe="") + "?by=name-desc") if all(w in (x["Name"] + " " + (x.get("Description") or "")).lower() for w in rest)]
    exact = lambda x: (x["Name"].lower() != q.lower(), -x.get("Popularity", 0), -x.get("NumVotes", 0)); return [_shape(x) for x in sorted(r, key=exact)[:150]]
def info(pk):
    if not pk: return []
    names(pk); return [_shape(r) for i in range(0, len(pk), 100) for r in _rpc("info?" + "&".join("arg[]=" + urllib.parse.quote(p, safe="") for p in pk[i:i + 100]))]
def installed():
    out = []; known = {}
    f = [n for n in alpm.foreign() if not n.endswith("-debug")]
    try: known = {r["name"]: r for r in info(f)}
    except Problem: pass
    for n in f: p = alpm.local()[n]; out.append({**known.get(n, {"votes": 0, "popularity": 0, "maintainer": "", "outdated": 0}), "name": n, "installedVersion": p["version"], "version": known.get(n, p)["version"], "desc": p["desc"], "size": p["size"], "isInstalled": True, "known": n in known, "origin": "aur"})
    return out
def updates():
    from .updates import newer
    loc = alpm.local(); return [{"name": r["name"], "old": loc[r["name"]]["version"], "new": r["version"], "desc": r["desc"], "url": r["page"], "outdated": r["outdated"]} for r in info(alpm.foreign()) if newer(r["version"], loc[r["name"]]["version"])]

def _git(*a, cwd=None): return run(["git", "-c", "core.hooksPath=/dev/null", "-c", "protocol.file.allow=never", *a], 90, True, {**C_ENV, "GIT_TERMINAL_PROMPT": "0"}, cwd)[1]
def download(base):
    """Fetch the recipe. Git only copies files here; hooks are off and nothing is executed."""
    names([base]); d = DIR / base; url = f"https://aur.archlinux.org/{base}.git"
    if (d / ".git").is_dir(): _git("fetch", "-q", "origin", cwd=d); _git("reset", "-q", "--hard", "origin/HEAD", cwd=d); _git("clean", "-fdxq", cwd=d)
    else: DIR.mkdir(parents=True, exist_ok=True); _git("clone", "-q", "--", url, str(d))
    if not (d / "PKGBUILD").exists(): raise Problem(f"{base} does not exist in the AUR")
    return d, _git("rev-parse", "HEAD", cwd=d).strip()
SUSPECT = [(r"\bcurl\b[^\n|]*\|\s*(ba|z)?sh|\bwget\b[^\n|]*\|\s*(ba|z)?sh", "downloads a script and runs it directly"), (r"\bsudo\b|\bpkexec\b", "asks for administrator rights itself"), (r"base64\s+(-d|--decode)", "contains encoded text that it decodes"),
           (r"\beval\b", "builds commands while running (eval)"), (r"(~|\$HOME|/home/)", "mentions your home folder"), (r"\b(npm|pip|bun|yarn)\s+(install|add)", "downloads extra packages that are not checksummed"), (r"systemctl\s+(--now\s+)?enable", "switches on a service"), (r"\bcrontab\b|authorized_keys|\.bashrc", "touches login or scheduled tasks")]
def recipe(name):
    """Everything a person needs to judge a recipe."""
    _on(); r = info([name])
    if not r: raise Problem(f"{name} is not in the AUR")
    r = r[0]; d, commit = download(r["base"]); files, flags = [], []
    for f in _git("ls-files", cwd=d).splitlines():
        p = d / f
        if p.is_symlink() or not p.is_file() or f == ".SRCINFO": continue
        t = p.read_bytes(); text = "" if b"\0" in t[:4096] else t[:120_000].decode("utf-8", "replace"); files.append({"name": f, "text": text or "(binary file)"})
        if f == "PKGBUILD" or f.endswith((".install", ".sh")):
            body = re.sub(r"(?m)^\s*#.*$", "", text); flags += [f"{f} {why}" for rx, why in SUSPECT if re.search(rx, body)]
    files.sort(key=lambda f: (f["name"] != "PKGBUILD", not f["name"].endswith(".install"), f["name"])); done = load(CACHE / "aur-built.json", {}).get(r["base"]); diff = ""
    if done and done != commit:
        try: diff = _git("diff", f"{done}..{commit}", "--", ".", ":!.SRCINFO", cwd=d)[:120_000]
        except Problem: pass
    return {**r, "commit": commit, "files": files, "diff": diff, "flags": flags, "sources": _srcinfo(d).get("source", []), "log": _git("log", "-8", "--format=%h  %ad  %s", "--date=short", cwd=d)}
def _srcinfo(d):
    out = {}
    for l in (d / ".SRCINFO").read_text(errors="replace").splitlines():
        k, s, v = l.strip().partition(" = ")
        if s: out.setdefault(k.removesuffix("_x86_64"), []).append(v)
    return out

def _missing(deps): return [l for l in run(pacman("-T", "--", *deps))[1].splitlines() if l] if deps else []
def _in_repo(dep): return run(pacman("-Sp", "--print-format", "%n", "--", dep))[0] == 0
def install(pk):
    """Plan an AUR build, including dependencies that are themselves in the AUR, each at the commit shown."""
    _on(); names(pk); todo, order, repo, seen = [(p, True) for p in pk], [], [], {}
    while todo:
        n, asked = todo.pop(0); r = info([n])
        if not r: raise Problem(f"{n} is needed but exists neither in the repositories nor in the AUR")
        base = r[0]["base"]
        if base in seen: order.remove(seen[base]); order.insert(0, seen[base]); continue
        d, commit = download(base); s = _srcinfo(d); it = seen[base] = {"name": n, "base": base, "dir": d, "commit": commit, "asked": asked, "info": r[0]}; order.insert(0, it)
        own = set(s.get("pkgname", [])) | {alpm.bare(x) for x in s.get("provides", [])}
        for dep in _missing([x for x in s.get("depends", []) + s.get("makedepends", []) + s.get("checkdepends", []) if alpm.bare(x) not in own]):
            if _in_repo(dep): repo.append(dep)
            else: todo.append((alpm.bare(dep), False))
        if len(seen) > 25: raise Problem("This needs more than 25 other AUR packages. Use a terminal for it.")
    repo = list(dict.fromkeys(repo)); recipes = []; warnings = [("danger", "The AUR is maintained by users, not by CachyOS or Arch. Building runs the recipe's scripts with access to your files. Read it, and install only what you trust.")]
    for it in order:
        x = recipe(it["name"]); recipes.append({"name": it["name"], "files": x["files"], "diff": x["diff"], "commit": it["commit"], "flags": x["flags"], "maintainer": x["maintainer"], "votes": x["votes"], "sources": x["sources"]})
        if x["commit"] != it["commit"]: raise Problem("The recipe changed just now. Try again.")
        warnings += [("warn", f"{it['name']}: {f}") for f in x["flags"]]
        if not x["maintainer"]: warnings.append(("warn", f"{it['name']} has no maintainer."))
        if x["outdated"]: warnings.append(("warn", f"{it['name']} is marked out of date."))
    if alpm.pending() and repo: raise Problem("Update the system first: this needs repository packages, and installing them now would be a partial upgrade.")
    loc, h = alpm.local(), helper(); steps, items = [], []
    for it in order:
        old = loc.get(it["name"]); items.append({"name": it["name"], "action": "upgrade" if old else "install", "old": old["version"] if old else "", "new": it["info"]["version"], "size": 0, "download": 0, "note": "AUR" if it["asked"] else "AUR, needed by it", "critical": "", "origin": "aur"})
        guard = step("Recipe check: the files differ from what you approved, so nothing was built. The check", ["git", "-C", str(it["dir"]), "diff", "--quiet", it["commit"], "--"]); steps.append(guard)
        if h: s = step(f"Build and install {it['name']} with {h}", [which(h), "-Bi", "--noconfirm", *(["--skipreview", "--sudo", "/usr/bin/pkexec"] if h == "paru" else ["--answerdiff", "None", "--answerclean", "None", "--sudo", "/usr/bin/pkexec"]), str(it["dir"])]); s["locks"] = True; steps.append(s)
        else:
            env = {"PKGDEST": str(OUT / it["base"]), "SRCDEST": str(CACHE / "aur-sources"), "PACMAN": "/usr/bin/pacman"}
            if not steps[:-1] and repo: steps.append(step("Install build tools and dependencies", pacman("-S", "--needed", "--asdeps", "--noconfirm", "--", *repo), True))
            steps.append(step(f"Build {it['name']}", lambda it=it: (_wipe(OUT / it["base"]), (CACHE / "aur-sources").mkdir(exist_ok=True), ["/usr/bin/makepkg", "-f", "--noconfirm", "--nodeps", "--clean"])[2], cwd=str(it["dir"]), env=env)); steps[-1]["label"] = f"Build {it['name']} with makepkg"
            def files(it=it):
                fs = [f for f in sorted((OUT / it["base"]).glob("*.pkg.tar*")) if not f.name.endswith(".sig") and "-debug-" not in f.name]
                want = [f for f in fs if f.name.rsplit("-", 3)[0] == it["name"]] or fs
                if not want: raise Problem("The build finished without producing a package")
                return pacman("-U", "--noconfirm", *([] if it["asked"] else ["--asdeps"]), "--", *map(str, want))
            steps.append(step(f"Install the built {it['name']} package", files, True))
    items += [{"name": alpm.bare(d), "action": "install", "old": "", "new": "", "size": 0, "download": alpm.sync().get(alpm.bare(d), {}).get("download", 0), "note": "needed to build or run it", "critical": "", "origin": alpm.origin(alpm.bare(d))} for d in repo]
    def after(): b = load(CACHE / "aur-built.json", {}); b.update({it["base"]: it["commit"] for it in order}); save(CACHE / "aur-built.json", b)
    if not h: warnings.append(("note", "No AUR helper is installed, so makepkg is used directly. You may be asked for your password more than once."))
    return jobs.plan("install", f"Build and install {', '.join(pk)} from the AUR", steps, items, "I have read it. Build", warnings, facts=[["Recipes to read", len(recipes)], ["Built with", h or "makepkg"]], extra={"recipes": recipes, "origin": "aur"}, after=after, danger=True)
def _wipe(d):
    import shutil
    if d.is_dir() and OUT in d.parents: shutil.rmtree(d)
    d.mkdir(parents=True, exist_ok=True)
