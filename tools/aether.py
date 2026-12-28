#!/usr/bin/env python3
"""Aether from source: dependencies, builds, tests, and a staged copy of what would be installed.

  aether.py list                       the components
  aether.py deps  [NAME...]            what is missing (installs nothing)
  aether.py build [NAME...]            build into build/; the source folders stay clean
  aether.py test  [NAME...]            the Rust unit tests, in a home folder of their own
  aether.py stage [NAME...] [--home DIR] [--out DIR]
                                          lay out all files as in a home folder, below build/stage, with a list of them
  aether.py check                      syntax, links, home paths, secrets, binaries

Nothing here installs, starts or changes anything outside build/ (or --out). Do not run it as root."""
import argparse, ast, concurrent.futures as cf, filecmp, hashlib, json, os, re, shutil, subprocess, sys, time, tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
BUILD = REPO / "build"
MANIFEST = tomllib.loads((REPO / "packaging/manifest.toml").read_text())
ALL = MANIFEST["component"]


def fail(text): sys.exit("aether: " + text)


def chosen(names, needs=True):
    """The named components (all if none is named), with those they need before them."""
    out = []
    def add(n):
        if n not in ALL: fail(f"no component called {n}; see: aether.py list")
        if n in out: return
        if needs:
            for x in ALL[n].get("needs", []): add(x)
        out.append(n)
    for n in names or ALL: add(n)
    return out


# ---------------------------------------------------------------- dependencies

def missing(packages):
    if not shutil.which("pacman"): fail("pacman is not here: only Arch Linux and CachyOS are supported")
    r = subprocess.run(["pacman", "-T", *sorted(set(packages))], capture_output=True, text=True)  # knows about "provides"
    if r.returncode not in (0, 127): fail("pacman -T: " + r.stderr.strip())
    return r.stdout.split()


def deps(names):
    names = chosen(names); need = set(); make = set(MANIFEST["build"]["makedeps"]); extra = {}
    for n in names:
        need |= set(ALL[n].get("requires", [])); make |= set(ALL[n].get("makedeps", []))
        for p, why in ALL[n].get("optional", {}).items(): extra.setdefault(p, []).append(f"{n}: {why}")
    lost, lost_make = missing(need), missing(make - need)
    print("Required, missing:  ", " ".join(lost) or "nothing")
    print("To build, missing:  ", " ".join(lost_make) or "nothing")
    print("Optional, missing:")
    for p in missing(extra): print(f"  {p:<22}{'; '.join(extra[p])}")
    if lost or lost_make: print("\nInstall them with:\n  sudo pacman -S --needed " + " ".join(lost + lost_make))
    return 1 if lost or lost_make else 0


# ---------------------------------------------------------------- builds and tests

def steps(names, kinds=("cargo", "make")): return [(n, b) for n in names for b in ALL[n].get("build", []) if b["kind"] in kinds]
def label(step): return step[1]["dir"].removeprefix("apps/")
def work(b): return BUILD / "work" / b["dir"].removeprefix("apps/")


def fresh(b):
    """A copy of the source to build in. Files that did not change keep their times, so only changes are built again."""
    src, dst = REPO / b["dir"], work(b); dst.mkdir(parents=True, exist_ok=True)
    keep = {f.relative_to(src) for f in src.rglob("*") if f.is_file()}
    for r in keep:
        if not (dst / r).exists() or not filecmp.cmp(src / r, dst / r, shallow=False): (dst / r).parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(src / r, dst / r)
    if b["kind"] == "cargo":
        for f in list(dst.rglob("*.rs")):
            if f.relative_to(dst) not in keep: f.unlink()
    return dst


def run_step(step, jobs, test):
    b, started = step[1], time.monotonic(); src = fresh(b); log = BUILD / "logs" / (label(step).replace("/", "-") + ("-test" if test else "") + ".log"); log.parent.mkdir(parents=True, exist_ok=True)
    env = {**os.environ, "CARGO_TARGET_DIR": str(BUILD / "cargo" / label(step))}
    if b["kind"] == "cargo":
        cmd = ["cargo", "test" if test else "build", "--locked", f"-j{jobs}"] + ([] if test else ["--release"])
        if test:  # tests may read or write settings: never yours
            home = BUILD / "testhome" / label(step); (home / "run").mkdir(parents=True, exist_ok=True); (home / "run").chmod(0o700)
            env = {k: v for k, v in env.items() if not k.startswith("XDG_") and k not in ("HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS")}
            env.update(CARGO_HOME=os.environ.get("CARGO_HOME", str(Path.home() / ".cargo")), HOME=str(home), XDG_RUNTIME_DIR=str(home / "run"))
    else: cmd = ["make", f"-j{jobs}", *([b["target"]] if "target" in b else [])]
    with log.open("w") as f: code = subprocess.run(cmd, cwd=src, env=env, stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
    if not code and not test: code = 0 if all(built(b, a).exists() for a, _ in b["out"]) else 1
    return step, code, time.monotonic() - started, log


def built(b, name): return BUILD / "cargo" / b["dir"].removeprefix("apps/") / "release" / name if b["kind"] == "cargo" else work(b) / name


def parallel(todo, test=False):
    if not todo: print("Nothing to do"); return 0
    cores = os.cpu_count() or 2; at_once = min(len(todo), 4, max(1, cores // 2)); jobs = max(1, cores // at_once); bad = 0
    with cf.ThreadPoolExecutor(at_once) as pool:
        for f in cf.as_completed([pool.submit(run_step, s, jobs, test) for s in todo]):
            step, code, took, log = f.result(); soft = step[1].get("optional", False)
            note = ""
            if test and not code: note = "  " + "; ".join(re.findall(r"^test result: (.*?); \d+ ignored", log.read_text(), re.M))
            print(f"{'ok    ' if not code else 'FAILED'}  {label(step):<24}{took:6.1f} s{note}" + (f"  see {log.relative_to(REPO)}" + (" (optional)" if soft else "") if code else ""), flush=True)
            bad += bool(code and not soft)
    return 1 if bad else 0


# ---------------------------------------------------------------- staging

def put(src, dst, home, rewrite):
    dst.parent.mkdir(parents=True, exist_ok=True)
    if src.is_symlink():
        dst.unlink(missing_ok=True); dst.symlink_to(os.readlink(src)); return
    data = src.read_bytes()
    try: text = data.decode()
    except UnicodeDecodeError: text = None
    if text is not None:
        for name, pat, new in rewrite:
            if src.name == name: text = re.sub(pat, new, text, flags=re.M)
        data = text.replace("@HOME@", home).encode()
    dst.write_bytes(data); dst.chmod(0o755 if os.access(src, os.X_OK) else 0o644)


def stage(names, home, out):
    out, real = out.resolve(), Path.home().resolve()
    if out == real or out in real.parents or any(out.is_relative_to(real / d) for d in (".config", ".local", ".cache")) or out.is_relative_to(REPO) and not out.is_relative_to(BUILD) or out in REPO.parents:
        fail(f"{out} is in use. Staging needs a folder of its own")
    mark = out / ".aether-stage"  # only a folder this program made is ever cleared
    if out.exists() and any(out.iterdir()) and not mark.is_file(): fail(f"{out} has other files in it; it stays as it is")
    out.mkdir(parents=True, exist_ok=True); mark.touch()
    if (out / "home").exists(): shutil.rmtree(out / "home")
    (out / "manifest.json").unlink(missing_ok=True)
    names, files, dropped = chosen(names), {}, []; tree = out / "home"
    def one(src, dst, policy, comp, rewrite):
        put(src, tree / dst, home, rewrite); p = tree / dst
        files[dst] = {"component": comp, "policy": policy, **({"link": os.readlink(p)} if p.is_symlink() else {"sha256": hashlib.sha256(p.read_bytes()).hexdigest(), "mode": oct(p.stat().st_mode & 0o777)})}
    def many(src, dst, policy, comp, rewrite):
        if not str(dst).endswith("/"): return one(src, dst, policy, comp, rewrite)
        for f in sorted(src.rglob("*")):
            if (f.is_symlink() or f.is_file()) and "__pycache__" not in f.parts: one(f, dst + str(f.relative_to(src)), policy, comp, rewrite)
    for n in names:
        c = ALL[n]; rw = c.get("rewrite", [])
        for src, dst, policy in c.get("files", []):
            if not (REPO / src).exists(): fail(f"{n}: {src} is missing")
            many(REPO / src, dst, policy, n, rw)
        for b in c.get("build", []):
            for a, dst in b["out"]:
                if built(b, a).exists(): many(built(b, a), dst, "replace", n, [])
                elif b.get("optional"): dropped.append(dst)
                else: fail(f"{n} is not built yet: aether.py build {n}")
        for at, to in c.get("links", []):
            (tree / at).parent.mkdir(parents=True, exist_ok=True); (tree / at).symlink_to(to); files[at] = {"component": n, "policy": "replace", "link": to}
    dead = [str(p.relative_to(tree)) for p in tree.rglob("*") if p.is_symlink() and not p.exists()]
    if dead: fail("links that lead nowhere: " + ", ".join(dead))
    units = {n: ALL[n]["enable"] for n in names if "enable" in ALL[n]}
    for n, us in units.items():
        for u in us:
            if not (tree / ".config/systemd/user" / u).exists(): fail(f"{n}: the unit {u} is not among its files")
    (out / "manifest.json").write_text(json.dumps({"home": home, "components": names, "enable": units, "left_out": dropped, "files": files}, indent=1) + "\n")
    print(f"{len(files)} files of {len(names)} components in {out}" + (f"; left out: {', '.join(dropped)}" if dropped else ""))
    return 0


# ---------------------------------------------------------------- checks of the source tree

SECRET = re.compile(r"sk-(?:ant-|proj-)?[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_\w{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----"
                    r"|(?i:api[_-]?key|secret|token|password)[\"']?\s*[:=]\s*[\"'][A-Za-z0-9_\-/+]{20,}[\"']")
MADE_UP = re.compile(r"MADEUP|bWFkZXVw|abcdefghijklmnop", re.I)  # invented keys in the unit tests of Nexus
HOMES = re.compile(r"/home/(?!robin\b|me\b|x\b|YOU\b|\.\.)([a-z_][\w-]*)")


def check():
    bad = []; note = lambda what, items: (print(f"{'ok    ' if not items else 'FAILED'}  {what}"), [print("         " + i) for i in items], bad.extend(items))
    ls = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=REPO, capture_output=True, text=True, check=True).stdout
    files = [REPO / f for f in ls.split("\0") if f]; files = [f for f in files if f.is_symlink() or f.exists()]; plain = [f for f in files if f.is_file() and not f.is_symlink()]
    rel = lambda f: str(f.relative_to(REPO)); text = {}
    for f in plain:
        try: text[f] = f.read_text()
        except UnicodeDecodeError: pass
    def out(cmd): r = subprocess.run(cmd, capture_output=True, text=True); return (r.stdout + r.stderr).strip() if r.returncode else ""
    def shebang(f, *names): return any(re.match(rf"#!.*\b{n}\b", text.get(f, "")) for n in names)
    note("links lead somewhere", [rel(f) for f in files if f.is_symlink() and not f.exists()])
    errors = []
    for f in text:
        try:
            if f.suffix == ".py" or shebang(f, "python3"): ast.parse(text[f], rel(f))
            elif f.suffix == ".json": json.loads(text[f])
            elif f.suffix == ".toml": tomllib.loads(text[f])
        except (SyntaxError, ValueError) as e: errors.append(f"{rel(f)}: {e}")
    note("Python, JSON and TOML", errors)
    sh = [(f, "bash" if shebang(f, "bash") or f.name == "settings.sh" else "sh") for f in text if f.suffix == ".sh" or shebang(f, "bash", "sh")]
    note(f"{len(sh)} shell scripts", [m for f, s in sh if (m := out([s, "-n", str(f)]))])
    lua = [f for f in text if f.suffix == ".lua"]
    if shutil.which("luac"): note(f"{len(lua)} Lua files", [m for f in lua if (m := out(["luac", "-p", str(f)]))])
    else: print("skipped  Lua (luac is not installed)")
    note("no home folder of a person", [f"{rel(f)}:{i}: {m[0]}" for f, t in text.items() for i, l in enumerate(t.splitlines(), 1) if (m := HOMES.search(l))])
    note("no secrets", [f"{rel(f)}:{i}" for f, t in text.items() for i, l in enumerate(t.splitlines(), 1) if SECRET.search(l) and not MADE_UP.search(l) and "/redact.rs" not in rel(f)])
    note("no compiled programs", [rel(f) for f in plain if f.read_bytes()[:4] == b"\x7fELF" or f.suffix in (".o", ".so", ".moc", ".pyc", ".log", ".db", ".zip")])
    note("everything in the manifest exists", [f"{n}: {s}" for n, c in ALL.items() for s in [x[0] for x in c.get("files", [])] + [b["dir"] for b in c.get("build", [])] if not (REPO / s).exists()] + [f"{n} needs {x}" for n, c in ALL.items() for x in c.get("needs", []) if x not in ALL])
    return 1 if bad else 0


def main():
    if os.geteuid() == 0: fail("do not run this as root")
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("command", choices=("list", "deps", "build", "test", "stage", "check")); p.add_argument("names", nargs="*", metavar="NAME")
    p.add_argument("--home", default=str(Path.home()), help="home folder to write into the staged files (default: yours)"); p.add_argument("--out", type=Path, default=BUILD / "stage")
    a = p.parse_args()
    if a.command == "list": print("\n".join(f"{n:<18}{c['title']}{'  (optional)' if c.get('optional_component') else ''}" for n, c in ALL.items())); return 0
    if a.command == "deps": return deps(a.names)
    if a.command == "build": return parallel(steps(chosen(a.names, bool(not a.names))))
    if a.command == "test": return parallel(steps(chosen(a.names, bool(not a.names)), ("cargo",)), test=True)
    if a.command == "stage": return stage(a.names, a.home.rstrip("/"), a.out)
    return check()


if __name__ == "__main__": sys.exit(main())
