"""Icons: themes on this computer, pictures you import, and named collections."""
import hashlib, os, re, struct
from pathlib import Path
from .common import CONFIG, DATA, DATA_HOME, HOME, Problem, cached, load, run, save, write

STORE = DATA / "icons"; COLLECTIONS = CONFIG / "collections.json"
ROOTS = [DATA_HOME / "icons", HOME / ".icons", Path("/usr/share/icons")]

def themes():
    out = {}
    for r in ROOTS:
        for d in sorted(r.iterdir()) if r.is_dir() else []:
            ix = d / "index.theme"
            if d.name in out or not ix.exists() and d.name != "hicolor": continue
            m = re.search(r"^Name=(.*)$", ix.read_text(errors="replace"), re.M) if ix.exists() else None
            if any((d / s).exists() for s in ("cursors",)) and not any(c.is_dir() and c.name != "cursors" for c in d.iterdir()): continue
            out[d.name] = m[1] if m else d.name
    return [{"id": k, "name": v} for k, v in out.items()]

def _index(theme):
    """icon name -> best file: a scalable one if there is one, otherwise the largest."""
    best = {}
    for r in ROOTS:
        for d, _, fs in os.walk(r / theme, followlinks=False):
            low = d.lower()
            if "cursor" in low or "symbolic" in low: continue
            m = re.search(r"(\d+)(?:x\d+)?(@2x?)?(?:/|$)", d[len(str(r / theme)):]); app = "/apps" in low
            px = 1000 if "scalable" in low else int(m[1]) * (2 if m[2] else 1) if m else 16
            for f in fs:
                n, ext = os.path.splitext(f)
                if ext not in (".svg", ".png", ".webp") or n.endswith("-symbolic"): continue
                score = (app, px + (200 if ext == ".svg" and px >= 48 else 0))
                if n not in best or score > best[n][0]: best[n] = (score, os.path.join(d, f), app)
    return {k: (v[1], v[2]) for k, v in best.items()}
def index(theme):
    if "/" in theme or theme.startswith("."): raise Problem("Not an icon theme")
    return cached(("icons", theme), tuple(os.stat(r / theme).st_mtime_ns for r in ROOTS if (r / theme).is_dir()), lambda: _index(theme))

def browse(theme, q="", limit=240):
    q = q.strip().lower(); hits = [(not app, n, p) for n, (p, app) in index(theme).items() if q in n.lower()]
    return [{"name": n, "path": p} for _, n, p in sorted(hits)[:limit]]

def lookup(name, theme):
    if not name or name.startswith("/"): return ""
    ix = index(theme); return ix[name][0] if name in ix else ""

def _ico(data):
    """The largest picture inside a Windows icon, as PNG."""
    bad = Problem("This ICO file is damaged"); best = None
    try:
        for i in range(struct.unpack_from("<H", data, 4)[0]):
            w, h, _, _, _, bpp, size, at = struct.unpack_from("<BBBBHHII", data, 6 + 16 * i); body = data[at:at + size]
            if size < 40 or len(body) < size: continue
            png = body[:8] == b"\x89PNG\r\n\x1a\n"
            if png: w, h = struct.unpack_from(">II", body, 16)  # the directory cannot hold sizes above 256
            else: bpp = struct.unpack_from("<H", body, 14)[0]; w, h = w or 256, h or 256
            if max(w, h) <= 4096 and (not best or (w * h, bpp) > best[0]): best = ((w * h, bpp), png, body, i)
    except struct.error: raise bad
    if not best: raise bad
    _, png, body, i = best
    if not png: body = struct.pack("<HHH", 0, 1, 1) + data[6 + 16 * i:18 + 16 * i] + struct.pack("<I", 22) + body  # an ICO with only this picture
    try:
        import gi; gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        load = GdkPixbuf.PixbufLoader(); load.write(body); load.close()
        return bytes(load.get_pixbuf().save_to_bufferv("png", [], [])[1])
    except Exception: raise bad

def take(path):
    """Copy a picture into our own store, so it survives the original being moved. Returns the new path."""
    p = Path(re.sub(r"^file://", "", str(path))).expanduser()
    if not p.is_file(): raise Problem("That file does not exist")
    if p.stat().st_size > 8_000_000: raise Problem("That picture is larger than 8 MB")
    data = p.read_bytes(); head = data[:4096].lstrip()
    if data[:8] == b"\x89PNG\r\n\x1a\n": ext = "png"
    elif data[:4] == b"RIFF" and data[8:12] == b"WEBP": ext = "webp"
    elif data[:4] == b"\0\0\1\0": data, ext = _ico(data), "png"
    elif b"<svg" in head or (head.startswith(b"<?xml") and b"<svg" in data[:20000]): ext = "svg"
    else: raise Problem("Choose an SVG, PNG, WebP or ICO picture")
    if ext == "svg":
        import xml.etree.ElementTree as ET
        if b"<!ENTITY" in data: raise Problem("This SVG uses entities, which are not accepted")
        try: ET.fromstring(data)
        except ET.ParseError as e: raise Problem(f"This SVG is damaged: {e}")
    if str(p).startswith(str(STORE) + "/"): return str(p)
    if ext == "webp":  # many programs cannot show WebP icons, so keep a PNG
        try:
            import gi; gi.require_version("GdkPixbuf", "2.0")
            from gi.repository import GdkPixbuf
            ok, buf = GdkPixbuf.Pixbuf.new_from_file_at_scale(str(p), 512, 512, True).save_to_bufferv("png", [], [])
            data, ext = bytes(buf), "png"
        except Exception: pass
    out = STORE / f"{re.sub(r'[^A-Za-z0-9_-]+', '-', p.stem)[:40]}-{hashlib.sha256(data).hexdigest()[:10]}.{ext}"
    if not out.exists(): write(out, data)
    return str(out)

def collections(): return load(COLLECTIONS, {})
def save_collection(name, icons):
    name = name.strip()
    if not name or len(name) > 60: raise Problem("Give the collection a name")
    c = collections(); c[name] = icons; save(COLLECTIONS, c)
def delete_collection(name): c = collections(); c.pop(name, None); save(COLLECTIONS, c)
