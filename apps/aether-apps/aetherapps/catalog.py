"""Discover: the AppStream catalogues of the repositories and Flathub, searchable in a small local database."""
import gzip, json, os, re, sqlite3, time
import xml.etree.ElementTree as ET
from pathlib import Path
from . import alpm, flatpaks
from .common import CACHE, DATA_HOME, Problem, cached, fetch, load, save, settings

SWC = Path("/usr/share/swcatalog"); DB = CACHE / "catalog.db"; LANG = "{http://www.w3.org/XML/1998/namespace}lang"
def _sources():
    out = [(p, "repo", SWC / "icons" / f"archlinux-arch-{p.name.split('.')[0]}") for p in sorted((SWC / "xml").glob("*.xml.gz"))]
    for root in (Path("/var/lib/flatpak"), DATA_HOME / "flatpak"):
        for p in root.glob("appstream/*/x86_64/active/appstream.xml.gz"): out.append((p, "flatpak:" + p.parts[-4], p.parent / "icons"))
    return out
def _plain(node):
    out = []
    for c in node:
        if c.get(LANG): continue
        if c.tag == "p": out.append(" ".join("".join(c.itertext()).split()))
        elif c.tag in ("ul", "ol"): out += ["•  " + " ".join("".join(i.itertext()).split()) for i in c if not i.get(LANG)]
    return "\n".join(out)
def _first(c, tag): return next((x.text or "" for x in c.findall(tag) if not x.get(LANG)), "")
def _build(sources):
    tmp = DB.with_suffix(".new"); tmp.unlink(missing_ok=True); db = sqlite3.connect(tmp)
    db.execute("create table app(key text primary key, id text, source text, pkg text, name text, summary text, cats text, words text, icon text, more text)")
    for path, source, icons in sources:
        have = {f.name: str(f) for s in ("64x64", "128x128") for f in (icons / s).glob("*.*")}
        with gzip.open(path) as f:
            for _, c in ET.iterparse(f):
                if c.tag != "component": continue
                if c.get("type") in ("desktop-application", "desktop", "console-application", "web-application") and _first(c, "name"):
                    i = c.findtext("id") or ""; b = c.find("bundle"); pkg = c.findtext("pkgname") or ((b.text or "").split("/")[1] if b is not None and b.text else "")
                    icon = next((have[x.text] for x in c.findall("icon") if x.get("type") == "cached" and x.text in have), "") or next((x.text for x in c.findall("icon") if x.get("type") == "stock"), "")
                    shots = []
                    for s in c.findall("screenshots/screenshot"):
                        im = sorted((x for x in s.findall("image") if (x.text or "").startswith("https://")), key=lambda x: abs(int(x.get("width") or 752) - 1100)); shots += [im[0].text.strip()] if im else []
                    d = c.find("description"); rel = c.find("releases/release"); more = {"description": _plain(d) if d is not None else "", "screenshots": shots[:8], "url": next((u.text for u in c.findall("url") if u.get("type") == "homepage"), ""), "licence": c.findtext("project_license") or "", "developer": (c.findtext("developer/name") or _first(c, "developer_name")),
                        "version": rel.get("version", "") if rel is not None else "", "news": _plain(rel.find("description")) if rel is not None and rel.find("description") is not None else "", "content": bool(c.find("content_rating")), "verified": any(v.get("key") == "flathub::verification::verified" and v.text == "true" for v in c.iter("value"))}
                    words = " ".join(x.text or "" for x in c.findall("keywords/keyword") if not x.get(LANG))
                    if pkg: db.execute("insert or ignore into app values(?,?,?,?,?,?,?,?,?,?)", (source + "/" + pkg + "/" + i, i.removesuffix(".desktop"), source, pkg, _first(c, "name"), _first(c, "summary"), ";".join(x.text or "" for x in c.findall("categories/category")), words, icon, json.dumps(more)))
                c.clear()
    db.execute(f"pragma user_version = {_version(sources)}"); db.commit(); db.close(); os.replace(tmp, DB)
def _version(sources): return sum(int(p.stat().st_mtime) * (i + 3) for i, (p, *_) in enumerate(sources)) % 2_000_000_000
import threading
_lock = threading.Lock()
def _db():
    s = _sources()
    if not s: raise Problem("There is no application catalogue. Install archlinux-appstream-data.")
    with _lock:
        if DB.exists():
            db = sqlite3.connect(DB)
            if db.execute("pragma user_version").fetchone()[0] == _version(s): return db
            db.close()
        _build(s)
    return sqlite3.connect(DB)

CATS = {"Development": ("Development",), "Gaming": ("Game",), "Multimedia": ("AudioVideo", "Audio", "Video"), "Graphics": ("Graphics",), "Internet": ("Network",), "Productivity": ("Office",), "Education": ("Education", "Science"), "Utilities": ("Utility",), "System Tools": ("System", "Settings")}
_asked = [0.0]
def _ratings():
    """Star ratings from ODRS, the review service GNOME Software and Discover use."""
    if not settings()["ratings"]: return {}
    f = CACHE / "ratings.json"
    if (not f.exists() or time.time() - f.stat().st_mtime > 7 * 86400) and time.time() - _asked[0] > 3600:
        _asked[0] = time.time(); threading.Thread(target=_fetch_ratings, args=(f,), daemon=True).start()  # never make Discover wait for it
    return cached("ratings", f.stat().st_mtime_ns if f.exists() else 0, lambda: load(f, {}))
def _fetch_ratings(f):
    from .jobs import emit
    try: save(f, {k: {a: b for a, b in v.items() if a.startswith(("star", "total"))} for k, v in json.loads(fetch("https://odrs.gnome.org/1.0/reviews/api/ratings", timeout=60)).items() if v.get("total", 0) >= 5}); emit("changed", "discover")
    except (Problem, ValueError, AttributeError): pass
def _star(r):
    n = r.get("total", 0)
    if n < 5: return None  # too few to mean anything
    return {"stars": round(sum(i * r.get(f"star{i}", 0) for i in range(1, 6)) / n, 1), "count": n}
def _rows(where="1", args=(), limit=5000): return _db().execute(f"select key,id,source,pkg,name,summary,cats,words,icon from app where {where} limit {limit}", args).fetchall()

def browse(q="", category="", limit=120):
    loc, sync, rate = alpm.local(), alpm.sync(), _ratings(); flat = {a["id"] for a in flatpaks.listing()}; words = q.lower().split(); groups = {}
    for key, i, src, pkg, name, summ, cats, kw, icon in _rows():
        if category and not set(cats.split(";")) & set(CATS.get(category, ())): continue
        low = name.lower(); hay = f"{low} {summ} {kw} {pkg}".lower()
        if words and not all(w in hay for w in words): continue
        repo = src == "repo"
        if repo and pkg not in sync: continue  # catalogued but no longer in the repositories
        score = (100 if low == q.lower() else 60 if words and low.startswith(words[0]) else 30 if words and words[0] in low else 0)
        r = rate.get(i) or rate.get(i + ".desktop") or {}; score += min(25, r.get("total", 0) ** 0.5)
        o = {"source": "repo" if repo else "flatpak", "origin": alpm.origin(pkg) if repo else "flatpak", "remote": "" if repo else src.split(":")[1], "pkg": pkg, "key": key, "version": sync[pkg]["version"] if repo else "", "size": sync[pkg]["size"] if repo else 0, "download": sync[pkg]["download"] if repo else 0, "isInstalled": pkg in (loc if repo else flat)}
        g = groups.setdefault(re.sub(r"[^a-z0-9]", "", low) or low, {"key": key, "id": i, "name": name, "summary": summ, "icon": icon, "score": score, "rating": _star(r), "sources": []})
        if not any(s["pkg"] == pkg and s["source"] == o["source"] for s in g["sources"]): g["sources"].append(o)
        g["score"] = max(g["score"], score); g["rating"] = g["rating"] or _star(r)
        if repo and not g["icon"]: g["icon"] = icon
    want = settings()["source"]; out = sorted(groups.values(), key=lambda g: (-g["score"], g["name"].lower()))[:limit]
    for g in out: g["sources"].sort(key=lambda s: s["source"] != want); g["isInstalled"] = any(s["isInstalled"] for s in g["sources"])
    return out
def detail(key):
    r = _db().execute("select id,source,pkg,name,summary,cats,icon,more from app where key=?", (key,)).fetchone()
    if not r: raise Problem("This application is no longer in the catalogue")
    more = json.loads(r[7]); same = next((g for g in browse(r[3]) if any(s["key"] == key for s in g["sources"])), None); rate = _ratings()
    if not settings()["screenshots"]: more["screenshots"] = []
    return {"key": key, "id": r[0], "pkg": r[2], "name": r[3], "summary": r[4], "categories": r[5].split(";"), "icon": r[6], **more, "sources": same["sources"] if same else [], "rating": same["rating"] if same else None}
def featured():
    out = []
    for c in CATS: out.append({"name": c, "apps": browse("", c, 8)})
    return out
def ready(): return DB.exists()
