"""AppImages: found, added to the desktop, never executed just to look inside."""
import re, shutil, struct, tempfile, time
from pathlib import Path
from . import entries, icons, jobs
from .common import CONFIG, HOME, USER_APPS, Problem, load, run, save, settings, which, write

REG = CONFIG / "appimages.json"
def registry(): return {k: v for k, v in load(REG, {}).items()}
def is_image(p):
    try:
        with open(p, "rb") as f: h = f.read(11)
        return h[:4] == b"\x7fELF" and h[8:10] == b"AI" and h[10] in (1, 2)
    except OSError: return False
def scan():
    reg = {v["path"]: k for k, v in registry().items()}; found = {}
    for d in settings()["appimageDirs"]:
        root = Path(d).expanduser()
        if not root.is_dir(): continue
        for p in [*root.glob("*"), *root.glob("*/*")]:
            if p.is_file() and not p.is_symlink() and (p.suffix.lower() == ".appimage" or p.stat().st_mode & 0o111 and p.stat().st_size > 200_000) and is_image(p): found[str(p)] = p
    for path in reg: found.setdefault(path, Path(path))
    out = []
    for path, p in sorted(found.items()):
        there = p.exists(); i = reg.get(path, ""); out.append({"path": path, "file": p.name, "folder": str(p.parent), "size": p.stat().st_size if there else 0, "modified": p.stat().st_mtime if there else 0, "exists": there, "runnable": there and bool(p.stat().st_mode & 0o100), "id": i, "name": registry()[i]["name"] if i else _guess(p.name)})
    return out
def _guess(f): return re.sub(r"[-_ ]?(x86_64|amd64|linux|v?\d[\d.]*\w*).*$", "", re.sub(r"(?i)\.appimage$", "", f), flags=re.I).replace("_", " ").strip(" -.") or f
def _offset(p):
    """Where the file system starts: right after the ELF part."""
    with open(p, "rb") as f:
        h = f.read(64); off, size, n = struct.unpack_from("<Q", h, 40)[0], struct.unpack_from("<H", h, 58)[0], struct.unpack_from("<H", h, 60)[0]; f.seek(off + size * (n - 1)); last = f.read(size)
        return max(off + size * n, struct.unpack_from("<Q", last, 24)[0] + struct.unpack_from("<Q", last, 32)[0] if len(last) >= 40 else 0)
def _peek(p):
    """Name and icon from inside, read with unsquashfs so the AppImage itself is not run."""
    if not which("unsquashfs"): return {}
    with tempfile.TemporaryDirectory() as t:
        try: s, _, _ = run(["unsquashfs", "-q", "-n", "-o", str(_offset(p)), "-d", t + "/x", str(p), "*.desktop", ".DirIcon", "*.png", "*.svg", "usr/share/icons"], 60)
        except (Problem, struct.error): return {}
        x = Path(t) / "x"; d = next(iter(x.glob("*.desktop")), None); got = {}
        if d and not d.is_symlink():
            e = entries.Entry(d.read_text(errors="replace")).all(); got = {k: e.get(k, "") for k in ("Name", "Comment", "Categories", "StartupWMClass")}; name = e.get("Icon", "")
            cand = [x / f"{name}.svg", x / f"{name}.png", *sorted(x.glob(f"usr/share/icons/**/{re.sub(r'[^A-Za-z0-9._-]', '', name)}.*"), key=lambda q: -q.stat().st_size), x / ".DirIcon"]
            for c in cand:
                try:
                    if c.resolve().is_relative_to(x.resolve()) and c.is_file(): got["icon"] = icons.take(c.resolve()); break
                except Problem: continue
        return got
def register(path, name="", icon=""):
    p = Path(path)
    if not is_image(p): raise Problem("This is not an AppImage")
    if any(v["path"] == str(p) for v in registry().values()): raise Problem("Already added")
    got = _peek(p); name = name.strip() or got.get("Name") or _guess(p.name); p.chmod(p.stat().st_mode | 0o100); i = entries.fresh("appimage", name); e = entries.Entry()
    for k, v in {"Name": entries.esc(name), "Comment": got.get("Comment") or None, "Exec": entries.join([str(p)]) + " %U", "Icon": icons.take(icon) if icon else got.get("icon") or "application-x-executable", "Categories": (got.get("Categories") or "Utility").rstrip(";") + ";", "StartupWMClass": got.get("StartupWMClass") or None, "Terminal": "false", entries.MARK: "appimage"}.items(): e.set(k, v)
    errors, warnings = entries.check(e)
    if errors: raise Problem("; ".join(errors))
    write(USER_APPS / f"{i}.desktop", e.text()); r = registry(); r[i] = {"path": str(p), "name": name, "size": p.stat().st_size, "added": time.time()}; save(REG, r); entries.refresh_mime(); return {"id": i, "warnings": warnings}
def unregister(i):
    from . import custom
    r = registry()
    if i not in r: raise Problem("Not in the list")
    r.pop(i); save(REG, r); (USER_APPS / f"{entries.check_id(i)}.desktop").unlink(missing_ok=True); custom.forget(i); entries.refresh_mime()
def remove(path):
    p = Path(path)
    if not is_image(p): raise Problem("This is not an AppImage")
    i = next((k for k, v in registry().items() if v["path"] == str(p)), "")
    return jobs.plan("remove", f"Delete {p.name}", [jobs.step("Move to the rubbish bin", ["/usr/bin/gio", "trash", "--", str(p)])], [{"name": p.name, "action": "remove", "old": "", "new": "", "size": p.stat().st_size, "download": 0, "note": str(p.parent), "critical": "", "origin": "appimage"}], "Move to bin", [("note", "The file goes to the rubbish bin, so you can bring it back. Its settings in your home folder are kept.")], after=(lambda: unregister(i)) if i else None, danger=True)
