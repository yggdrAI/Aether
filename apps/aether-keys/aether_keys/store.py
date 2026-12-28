"""Your changes: kept in state.json, checked, put in place, and taken back if anything is wrong.
No change is written before Hyprland itself has test-read the whole configuration with it."""
import contextlib, fcntl, json, os, re, shutil, tempfile, time, uuid
from pathlib import Path
from . import actions, apps, db, keys, presets
from .common import BACKUPS, CONFIG, DATA, HOME, HYPR, RUNTIME, STATE, Problem, digest, load, now, run, short, write

FILE, LUA, HISTORY = CONFIG / "state.json", CONFIG / "changes.lua", STATE / "history.jsonl"
HOOK = HYPR / "config/aether-keys.lua"
SAFE = {"exec", "dsp", "snap", "snapmenu", "snapundo", "tile", "free", "immersive", "minimise", "desktop", "zoom"}


def read():
    s = load(FILE, None)
    if s is None:
        if FILE.exists(): raise Problem(f"{short(FILE)} cannot be read. Restore it from a backup, or move it away to start fresh.")
        s = {}
    s.setdefault("version", 1); s.setdefault("active", "default"); s.setdefault("profiles", {}); s.setdefault("apps", {}); s.setdefault("texts", {})
    for pid, title, note, _ in presets.BUILTIN: s["profiles"].setdefault(pid, {"title": title, "note": note, "builtin": True, "set": [], "add": []})
    if s["active"] not in s["profiles"]: s["active"] = "default"
    return s


def profile(s, pid=None): return s["profiles"][pid or s["active"]]


@contextlib.contextmanager
def alone():
    """One change at a time, also between the window and the command line."""
    CONFIG.mkdir(parents=True, exist_ok=True)
    with open(CONFIG / ".lock", "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX); yield


# ---- to Lua
def lua(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, str): return '"' + "".join(c if c.isprintable() and c not in '"\\' else "".join(f"\\{b:03d}" for b in c.encode()) for c in v) + '"'
    if isinstance(v, dict): return "{ " + ", ".join((k if re.fullmatch(r"[a-z_]\w*", k) and k not in ("end", "repeat", "function", "local", "in", "or", "and", "not", "if") else f"[{lua(k)}]") + " = " + lua(x) for k, x in v.items()) + " }"
    if isinstance(v, (list, tuple)): return "{ " + ", ".join(map(lua, v)) + " }"
    raise Problem("Cannot be written to the configuration: " + repr(v)[:80])


def opts(e, name): return {**{k: True for k in db.OPTS if (e or {}).get(k)}, "description": name}


def text(p, pid, stamp):
    rows = []
    for c in p["set"]:
        r = {k: c[k] for k in ("id", "base", "mark")}
        if c.get("off"): r["off"] = True
        else:
            if c.get("keys"): r["keys"] = c["keys"]
            if c.get("act"): r["act"] = c["act"]
            if "opts" in c or c.get("act"): r["opts"] = opts(c.get("opts"), c.get("name", ""))
        rows.append(r)
    new = [{"id": a["id"], "keys": a["keys"], "act": a["act"], "opts": opts(a.get("opts"), a["name"])} for a in p["add"] if not a.get("off") and a.get("keys")]
    return "\n".join([f"-- Made by Aether Keys from state.json: the profile \"{p['title']}\". Change it in the Aether Keys window; this file is replaced each time.",
                      "return {", f"  profile = {lua(pid)}, stamp = {lua(stamp)},", "  set = {", *[f"    {lua(r)}," for r in rows], "  },", "  add = {", *[f"    {lua(r)}," for r in new], "  },", "}"]) + "\n"


# ---- checking and putting in place
def rehearse(changes):
    """Hyprland reads the whole configuration with the new changes, in a process of its own that draws nothing."""
    with tempfile.TemporaryDirectory(prefix="aether-keys-") as d:
        f = Path(d, "changes.lua"); f.write_text(changes); out = Path(d, "dump.json"); Path(d, "rt").mkdir(mode=0o700)
        env = {k: v for k, v in os.environ.items() if k not in ("HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "DISPLAY", "DBUS_SESSION_BUS_ADDRESS")}
        env.update(KEYSTATION_CHANGES=str(f), KEYSTATION_DUMP=str(out), XDG_RUNTIME_DIR=str(Path(d, "rt")))
        code, o, e = run("Hyprland", "--verify-config", "-c", HYPR / "hyprland.lua", env=env, timeout=15)
        if not out.exists():
            errs = [l for l in re.sub(r"\x1b\[[0-9;]*m", "", o + e).splitlines() if "rror" in l and "Socket2" not in l]
            raise Problem("Hyprland could not read the configuration, so nothing was changed. " + (errs[0][-300:] if errs else "It gave no reason."))
        return json.loads(out.read_text())


def confirm(dump, p, stamp):
    """The result must be exactly what was asked for."""
    if dump.get("stamp") != stamp: return "Hyprland did not take the new version"
    bad = [x for x in dump["problems"] if x.get("id") not in {c["id"] for c in p["set"] if c.get("waiting")}]
    known = {b["id"]: b for b in dump["binds"]}
    lost = [x for x in bad if "no longer in your configuration" in x["text"]]
    hard = [x for x in bad if x not in lost]
    if hard: return hard[0]["text"]
    made = {m["id"]: m for m in dump["made"]}
    for a in p["add"]:
        if not a.get("off") and a.get("keys") and keys.from_mask(made.get(a["id"], {}).get("mods"), made.get(a["id"], {}).get("key") or "", made.get(a["id"], {}).get("code")) != keys.parse(a["keys"]): return f"{a['name']} did not get its keys"
    for c in p["set"]:
        if c["id"] in known and c["id"] not in {x.get("id") for x in lost} and not known[c["id"]].get("off"): return f"{c.get('name', c['id'])} did not change"
    return ""


def commit(new, note, kind="change", backup=True):
    """Checks, backs up, writes, applies and checks again. On any failure everything is as before."""
    old = read(); p, pid = profile(new), new["active"]
    stamp = uuid.uuid4().hex[:12]
    changes = text(p, pid, stamp)
    same = {k: v for k, v in profile(old).items() if k in ("set", "add")} == {k: v for k, v in p.items() if k in ("set", "add")} and old["active"] == pid and LUA.exists()
    if not same:
        why = confirm(rehearse(changes), p, stamp)
        if why: raise Problem("Nothing was changed. Hyprland tried it and said: " + why)
    if backup: make_backup("Before: " + note, auto=True)
    touched = [FILE, LUA]
    todo = [a for a in apps_now() if new["apps"].get(a.id, {}) != old["apps"].get(a.id, {})]
    for a in todo: touched += a.files()
    before = {f: f.read_bytes() if f.exists() else None for f in touched}
    try:
        for a in todo: a.write(new["apps"].get(a.id, {}))
        write(FILE, json.dumps(new, indent=1, ensure_ascii=False) + "\n")
        if not same:
            write(LUA, changes)
            why = apply(p, stamp)
            if why: raise Problem("The change was taken back. " + why)
    except BaseException:
        for f, b in before.items():
            if b is None: f.unlink(missing_ok=True)
            else: write(f, b.decode())
        for a in todo:
            with contextlib.suppress(Problem, OSError): a.write(old["apps"].get(a.id, {}))
        if not same: run("hyprctl", "eval", "Aether Keys.apply()", timeout=5)
        raise
    STATE.mkdir(parents=True, exist_ok=True)
    with open(HISTORY, "a") as f: f.write(json.dumps({"id": stamp, "t": now(), "kind": kind, "note": note, "profile": p["title"], "before": old}, ensure_ascii=False) + "\n")
    trim()
    return new


def apply(p, stamp):
    code, out, err = run("hyprctl", "eval", "Aether Keys.apply()", timeout=5)
    if not out.strip().startswith("ok"): return "Hyprland answered: " + (out.strip() or err.strip() or "nothing")[:200]
    return confirm(db.live(), p, stamp)


def trim(keep=200):
    lines = HISTORY.read_text().splitlines()
    if len(lines) > keep + 40: write(HISTORY, "\n".join(lines[-keep:]) + "\n")


def history():
    out = []
    if HISTORY.exists():
        for l in HISTORY.read_text().splitlines():
            with contextlib.suppress(ValueError): out.append(json.loads(l))
    return out[::-1]


_apps = None
def apps_now():
    global _apps, silent
    if _apps is None: _apps, silent = apps.found()
    return _apps


# ---- backups: plain copies, so they can be used without Aether Keys too
def sources():
    out = [f for f in sorted(HYPR.rglob("*")) if f.is_file() and f.suffix in (".lua", ".conf")]
    out += [f for f in (FILE, LUA) if f.exists()]
    for a in apps_now():
        if a.editable: out += [f for f in a.files() if f.exists()]
    return out


def make_backup(note, auto=False):
    files = {str(f.relative_to(HOME)): digest(f) for f in sources()}
    old = backups()
    core = lambda d: {k: v for k, v in d.items() if not k.startswith(".config/aether-keys/")} # your changes are in the history already
    if auto and old and core(old[0]["files"]) == core(files): return None
    i = time.strftime("%Y-%m-%d_%H%M%S") + ("" if not (BACKUPS / time.strftime("%Y-%m-%d_%H%M%S")).exists() else "-" + uuid.uuid4().hex[:3])
    d = BACKUPS / i
    for rel in files: (d / "files" / rel).parent.mkdir(parents=True, exist_ok=True); shutil.copy2(HOME / rel, d / "files" / rel)
    write(d / "about.json", json.dumps({"t": now(), "note": note, "auto": auto, "files": files}, indent=1))
    autos = [b for b in backups() if b["auto"]]
    for b in autos[25:]: shutil.rmtree(BACKUPS / b["id"]) # only Aether Keys's own automatic copies
    return i


def backups():
    out = []
    for f in sorted(BACKUPS.glob("*/about.json"), reverse=True) if BACKUPS.is_dir() else []:
        a = load(f, None)
        if a: out.append({"id": f.parent.name, **a})
    return out


def backup_diff(i):
    b = next((b for b in backups() if b["id"] == i), None)
    if not b: raise Problem("That backup is gone")
    rows = []
    for rel, h in b["files"].items():
        now_ = HOME / rel
        if not now_.exists(): rows.append({"file": rel, "state": "missing now"})
        elif digest(now_) != h: rows.append({"file": rel, "state": "different"})
    return {"id": i, "note": b["note"], "t": b["t"], "rows": rows, "count": len(b["files"])}


def restore_backup(i, files):
    """Puts the chosen files back. The configuration as it is now is backed up first."""
    diff = {r["file"] for r in backup_diff(i)["rows"]}
    todo = [f for f in files if f in diff]
    if not todo: raise Problem("Those files are already the same")
    make_backup("Before restoring " + i)
    before = {f: (HOME / f).read_bytes() if (HOME / f).exists() else None for f in todo}
    old = read()
    try:
        for f in todo: write(HOME / f, (BACKUPS / i / "files" / f).read_text())
        s = read(); stamp = uuid.uuid4().hex[:12]; changes = text(profile(s), s["active"], stamp)
        rehearse(changes)
        write(LUA, changes)
    except BaseException:
        for f, b in before.items():
            if b is None: (HOME / f).unlink(missing_ok=True)
            else: write(HOME / f, b.decode())
        raise
    run("hyprctl", "reload", timeout=8)
    for a in apps_now():
        if a.editable and s["apps"].get(a.id) != old["apps"].get(a.id):
            with contextlib.suppress(Problem, OSError): a.write(s["apps"].get(a.id, {}))
    STATE.mkdir(parents=True, exist_ok=True)
    with open(HISTORY, "a") as f: f.write(json.dumps({"id": stamp, "t": now(), "kind": "restore", "note": f"Restored {len(todo)} file{'s' if len(todo) > 1 else ''} from the backup of {i}", "profile": profile(s)["title"], "before": old}) + "\n")
