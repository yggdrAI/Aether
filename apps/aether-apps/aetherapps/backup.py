"""Backups of personalisation: icons, entries, dock, launcher. Never programs or their data."""
import hashlib, io, json, re, time, zipfile
from pathlib import Path
from . import custom, entries, icons
from .common import DATA, Problem, USER_APPS, load, save, write

SNAPS = DATA / "snapshots"; KEEP = 40
JSONS = {"overrides.json": entries.OVERRIDES, "dock.json": custom.DOCK, "launcher.json": custom.LAUNCH, "collections.json": icons.COLLECTIONS}
def _made(p): return entries.Entry(p.read_text(errors="replace")).get(entries.MARK) == "shortcut"

def _collect():
    out = {n: p.read_bytes() for n, p in JSONS.items() if p.exists()}
    for p in sorted(USER_APPS.glob("*.desktop")):
        if _made(p): out[f"applications/{p.name}"] = p.read_bytes()
    for p in sorted(entries.ORIGINALS.glob("*.desktop")): out[f"originals/{p.name}"] = p.read_bytes()
    for p in sorted(icons.STORE.glob("*")): out[f"icons/{p.name}"] = p.read_bytes()
    return out
def _hash(files): return hashlib.sha256(b"".join(n.encode() + b"\0" + hashlib.sha256(d).digest() for n, d in sorted(files.items()) if not n.startswith("icons/"))).hexdigest()
def _pack(files, note):
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("about.json", json.dumps({"kind": "aether-apps-personalisation", "version": 1, "time": time.time(), "note": note, "hash": _hash(files)}))
        for n, d in files.items(): z.writestr(n, d)
    return b.getvalue()

def snapshot(note):
    """Keep the state before a change, unless the newest copy already has it."""
    files = _collect(); have = listing()
    if have and have[0]["hash"] == _hash(files): return
    t = time.time(); write(SNAPS / f"{int(t * 1000)}.zip", _pack(files, note))
    for old in sorted(SNAPS.glob("*.zip"))[:-KEEP]: old.unlink()
def _about(z):
    try: a = json.loads(z.read("about.json"))
    except (KeyError, ValueError): raise Problem("This is not a personalisation backup")
    if a.get("kind") != "aether-apps-personalisation": raise Problem("This is not a personalisation backup")
    return a
def listing():
    out = []
    for p in sorted(SNAPS.glob("*.zip"), reverse=True):
        try:
            with zipfile.ZipFile(p) as z: a = _about(z)
            out.append({"id": p.stem, "time": a["time"], "note": a["note"], "hash": a["hash"], "size": p.stat().st_size})
        except (zipfile.BadZipFile, Problem): continue
    return out

SAFE = re.compile(r"^(?:(?:overrides|dock|launcher|collections)\.json|(?:applications|originals)/[A-Za-z0-9_@. +-]+\.desktop|icons/[A-Za-z0-9_-]+\.(?:svg|png|webp))$")
def _open(path):
    try: z = zipfile.ZipFile(Path(re.sub(r"^file://", "", path)).expanduser())
    except (OSError, zipfile.BadZipFile): raise Problem("This file cannot be opened as a backup")
    with z:
        a = _about(z); files = {}
        for i in z.infolist():
            if i.filename == "about.json": continue
            if not SAFE.match(i.filename) or "/." in i.filename or i.file_size > 8_000_000: raise Problem(f"The backup contains something unexpected: {i.filename}")
            files[i.filename] = z.read(i)
    if sum(map(len, files.values())) > 200_000_000: raise Problem("The backup is too large")
    for n in JSONS:
        if n in files:
            try: ok = isinstance(json.loads(files[n]), dict)
            except ValueError: ok = False
            if not ok: raise Problem(f"{n} in the backup is damaged")
    return a, files
def _snap(id):
    p = SNAPS / f"{int(id)}.zip"
    if not p.exists(): raise Problem("That backup no longer exists")
    return p

def preview(path="", id=""):
    """What a backup would bring, including every command it would add."""
    a, files = _open(str(_snap(id) if id else path)); cmds = []
    for n, d in files.items():
        if n.endswith(".desktop"): e = entries.Entry(d.decode(errors="replace")); cmds.append({"name": e.get("Name"), "exec": e.get("Exec")})
    for i, c in json.loads(files.get("overrides.json", b"{}")).items():
        if "Exec" in c: cmds.append({"name": i, "exec": c["Exec"]})
    items = json.loads(files.get("dock.json", b"{}"))
    return {"time": a["time"], "note": a["note"], "commands": cmds, "pins": len(items.get("pinned", [])), "icons": sum(n.startswith("icons/") for n in files), "changed": len(json.loads(files.get("overrides.json", b"{}")))}

def apply(path="", id=""):
    a, files = _open(str(_snap(id) if id else path)); snapshot("Before restoring a backup")
    for p in USER_APPS.glob("*.desktop"):
        if _made(p) and f"applications/{p.name}" not in files: p.unlink()
    # your own files that were edited go back to their original first
    save(entries.OVERRIDES, {}); entries.sync_all()
    for n, d in files.items():
        if n.startswith("icons/"): write(icons.STORE / n[6:], d)
        elif n.startswith("applications/"): write(USER_APPS / n[13:], d)
        elif n.startswith("originals/"): write(entries.ORIGINALS / n[10:], d)
    for n, p in JSONS.items():
        if n in files: write(p, files[n])
        elif n in ("overrides.json", "collections.json"): save(p, {})
    entries.sync_all()
def undo():
    now = _hash(_collect()); s = next((s for s in listing() if s["hash"] != now), None)
    if not s: raise Problem("There is nothing to go back to")
    apply(id=s["id"]); return s
def export(path):
    p = Path(re.sub(r"^file://", "", path)).expanduser()
    if p.suffix != ".zip": p = p.with_name(p.name + ".zip")
    write(p, _pack(_collect(), "Exported")); return str(p)
