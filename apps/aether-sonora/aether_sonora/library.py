"""Your own music: finds files, reads their tags with ffprobe, keeps everything in SQLite."""
import hashlib, json, os, re, sqlite3, subprocess, threading, time, unicodedata
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from .common import CACHE, DSP, STATE, Problem

TYPES = {".mp3", ".flac", ".ogg", ".oga", ".opus", ".m4a", ".m4b", ".aac", ".wav", ".aif", ".aiff", ".wma", ".ape", ".wv", ".mka", ".alac", ".dsf", ".mpc", ".tta"}
COVERS = ("cover", "folder", "front", "album", "albumart")
ART = CACHE / "art"
SCHEMA = """
create table if not exists tracks(id integer primary key, path text unique not null, mtime real, size integer, title text, artist text, albumartist text, album text, akey text,
  track integer, disc integer, year integer, genre text, composer text, duration real, codec text, rate integer, bits integer, bitrate integer, channels integer, art text, words text, added real, find text);
create index if not exists t_album on tracks(akey); create index if not exists t_artist on tracks(albumartist);
create table if not exists favs(track integer primary key references tracks(id) on delete cascade, at real);
create table if not exists plays(track integer references tracks(id) on delete cascade, at real); create index if not exists p_at on plays(at); create index if not exists p_t on plays(track);
create table if not exists playlists(id integer primary key, name text, made real);
create table if not exists items(id integer primary key, list integer references playlists(id) on delete cascade, track integer references tracks(id) on delete cascade, pos real);
create table if not exists peaks(track integer primary key references tracks(id) on delete cascade, mtime real, v text);
create table if not exists lyrics(track integer primary key references tracks(id) on delete cascade, at real, synced text, plain text, source text);
"""
def fold(s): return "".join(c for c in unicodedata.normalize("NFKD", s or "") if not unicodedata.combining(c)).casefold()
def number(s):
    m = re.match(r"\s*(\d+)", str(s or "")); return int(m[1]) if m else None

def probe(path):
    """Tags and technical data of one file, or None if it holds no sound."""
    r = subprocess.run(["ffprobe", "-v", "error", "-show_format", "-show_streams", "-of", "json", "file:" + str(path)], capture_output=True, timeout=30, stdin=subprocess.DEVNULL)
    try: d = json.loads(r.stdout)
    except ValueError: return None
    s = next((s for s in d.get("streams", []) if s.get("codec_type") == "audio"), None)
    if not s: return None
    f = d.get("format", {}); tags = {k.lower(): v for src in (s.get("tags", {}), f.get("tags", {})) for k, v in src.items()}
    g = lambda *k: next((str(tags[x]).strip() for x in k if str(tags.get(x, "")).strip()), "")
    p = Path(path); title, artist = g("title"), g("artist", "album_artist", "albumartist")
    if not title: # "03 - Artist - Title" and the like
        bits = [b.strip() for b in re.sub(r"^\d{1,3}[\s._-]+", "", p.stem).split(" - ")]; title = bits[-1] or p.stem
        if len(bits) > 1 and not artist: artist = bits[0]
    album = g("album"); aa = g("album_artist", "albumartist", "album artist") or artist or "Unknown artist"
    words = next((str(v) for k, v in tags.items() if (k.startswith("lyrics") or k in ("unsyncedlyrics", "unsynced lyrics", "uslt", "syncedlyrics")) and str(v).strip()), "")
    dur = float(s.get("duration") or f.get("duration") or 0); bits = number(s.get("bits_per_raw_sample")) or number(s.get("bits_per_sample")) or None
    y = re.search(r"\d{4}", g("originaldate", "originalyear", "date", "year", "tdor"))
    return dict(title=title, artist=artist or "Unknown artist", albumartist=aa, album=album or "Single tracks", akey=hashlib.sha1((fold(aa) + "\0" + (fold(album) if album else "")).encode()).hexdigest()[:16],
                track=number(g("track", "tracknumber")), disc=number(g("disc", "discnumber")) or 1, year=int(y[0]) if y else None, genre=g("genre"), composer=g("composer"), duration=dur, codec=s.get("codec_name", ""),
                rate=number(s.get("sample_rate")), bits=bits, bitrate=number(f.get("bit_rate")), channels=s.get("channels"), words=words, picture=any(x.get("codec_type") == "video" for x in d["streams"]))

def cover(path, key, inside):
    """Two sizes of the album's picture, made once: from the folder, else from inside the file."""
    big, small = ART / (key + ".jpg"), ART / (key + "-s.jpg")
    if big.exists() and small.exists(): return str(big)
    src = None
    try:
        pics = sorted(f for f in Path(path).parent.iterdir() if f.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp") and f.stem.lower().startswith(COVERS))
        src = min(pics, key=lambda f: next(i for i, c in enumerate(COVERS) if f.stem.lower().startswith(c))) if pics else None
    except OSError: pass
    if src is None and not inside: return ""
    ART.mkdir(parents=True, exist_ok=True, mode=0o700); tmp = f".{key}-{threading.get_ident()}"
    a, b = ART / (tmp + "a.jpg"), ART / (tmp + "b.jpg")
    crop = "crop='min(iw,ih)':'min(iw,ih)'"
    try:
        r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "file:" + str(src or path), "-filter_complex", f"[0:v:0]{crop},split[x][y];[x]scale='min(900,iw)':-1[p];[y]scale=240:-1[q]", "-map", "[p]", "-frames:v", "1", "-q:v", "3", str(a), "-map", "[q]", "-frames:v", "1", "-q:v", "4", str(b)], capture_output=True, timeout=30, stdin=subprocess.DEVNULL)
        if r.returncode or not a.exists() or not b.exists(): return ""
        os.replace(b, small); os.replace(a, big); return str(big)
    except subprocess.TimeoutExpired: return ""
    finally:
        for f in (a, b): f.unlink(missing_ok=True)

COLS = "t.id,t.title,t.artist,t.albumartist,t.album,t.akey,t.track,t.disc,t.year,t.genre,t.duration,t.codec,t.rate,t.bits,t.bitrate,t.art,t.path,(f.track is not null) as fav"
FROM = "tracks t left join favs f on f.track=t.id"
SORT = {"artist": "fold(t.albumartist),coalesce(t.year,9999),fold(t.album),t.disc,t.track,fold(t.title)", "title": "fold(t.title)", "album": "fold(t.album),t.disc,t.track", "year": "coalesce(t.year,0) desc,fold(t.album),t.disc,t.track",
        "added": "t.added desc,t.disc,t.track", "duration": "t.duration desc", "plays": "(select count(*) from plays p where p.track=t.id) desc,fold(t.title)"}

class Library:
    def __init__(self, changed):
        STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.lock, self.changed = threading.RLock(), changed
        self.db = sqlite3.connect(STATE / "library.db", check_same_thread=False, isolation_level=None); os.chmod(STATE / "library.db", 0o600)
        self.db.row_factory = sqlite3.Row; self.db.create_function("fold", 1, fold, deterministic=True)
        self.db.executescript("pragma journal_mode=wal; pragma foreign_keys=on; pragma synchronous=normal;" + SCHEMA)
        self.scan_state = {"on": False, "done": 0, "total": 0}; self.again = False
    def q(self, sql, *a):
        with self.lock: return [dict(r) for r in self.db.execute(sql, a)]
    def x(self, sql, *a):
        with self.lock: return self.db.execute(sql, a)
    def one(self, sql, *a): r = self.q(sql, *a); return r[0] if r else None

    # ---- finding files
    def scan(self, folders):
        with self.lock:
            if self.scan_state["on"]: self.again = True; return
            self.scan_state = {"on": True, "done": 0, "total": 0}
        self.changed()
        try:
            while True:
                self.again = False; self._scan(folders() if callable(folders) else folders)
                if not self.again: break
        finally: self.scan_state = {"on": False, "done": 0, "total": 0}; self.changed()
    def _scan(self, folders):
        seen, roots = {}, [os.path.realpath(f) for f in folders]; there = [r for r in roots if os.path.isdir(r)]
        for r in there:
            for base, dirs, files in os.walk(r):
                dirs[:] = [d for d in dirs if not d.startswith(".")]
                for f in files:
                    if os.path.splitext(f)[1].lower() in TYPES and not f.startswith("."):
                        p = os.path.join(base, f)
                        try: s = os.stat(p); p.encode()
                        except (OSError, UnicodeEncodeError): continue
                        seen[p] = (s.st_mtime, s.st_size)
        have = {r["path"]: (r["id"], r["mtime"], r["size"]) for r in self.q("select id,path,mtime,size from tracks")}
        under = lambda p, rs: any(p == r or p.startswith(r.rstrip("/") + "/") for r in rs)
        # A folder that is missing now (a drive not plugged in) keeps its tracks; one taken off the list does not
        gone = [i for p, (i, _, _) in have.items() if p not in seen and (under(p, there) or not under(p, roots))]
        fresh = [p for p, v in seen.items() if p not in have or have[p][1:] != v]; self.scan_state.update(total=len(fresh)); self.changed()
        # A moved file keeps its favourites and playlists: same size and same tags as one that vanished
        lost = {(r["size"], r["title"], r["artist"], round(r["duration"] or 0)): r["id"] for i in gone for r in [self.one("select * from tracks where id=?", i)]}
        def work(p):
            try: return p, probe(p)
            except (subprocess.TimeoutExpired, OSError): return p, None
        with ThreadPoolExecutor(4) as pool:
            for n, (p, d) in enumerate(pool.map(work, fresh), 1):
                if d:
                    d["art"] = cover(p, d["akey"], d.pop("picture")); mt, size = seen[p]; d.update(path=p, mtime=mt, size=size, find=fold(" ".join([d["title"], d["artist"], d["albumartist"], d["album"], d["genre"]])))
                    old = have.get(p, (None,))[0] or lost.pop((size, d["title"], d["artist"], round(d["duration"])), None)
                    if old in gone: gone.remove(old)
                    if old: self.x(f"update tracks set {','.join(k + '=?' for k in d)} where id=?", *d.values(), old)
                    else: d["added"] = time.time(); self.x(f"insert into tracks({','.join(d)}) values({','.join('?' * len(d))})", *d.values())
                self.scan_state["done"] = n
                if n % 25 == 0: self.changed()
        for i in gone: self.x("delete from tracks where id=?", i)
        # Tracks of an album without a picture of their own share the album's
        self.x("update tracks set art=(select max(b.art) from tracks b where b.akey=tracks.akey) where coalesce(art,'')=''")
        keep = {r["akey"] for r in self.q("select distinct akey from tracks")}
        for f in ART.glob("*.jpg") if ART.exists() else ():
            if f.name.split(".")[0].removesuffix("-s") not in keep: f.unlink(missing_ok=True)

    # ---- asking
    def count(self): return self.one("select count(*) n, count(distinct akey) albums, count(distinct albumartist) artists, coalesce(sum(duration),0) secs from tracks")
    def match(self, words):
        w = [x for x in fold(words).split() if x][:8]; esc = lambda s: s.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
        return " and ".join(["t.find like ? escape '\\'"] * len(w)) or "1", [f"%{esc(x)}%" for x in w]
    def tracks(self, words="", kind="all", key="", sort="artist", genre="", limit=5000):
        cond, args = self.match(words); order = SORT.get(sort, SORT["artist"]); src = FROM
        if genre: cond += " and t.genre=?"; args.append(genre)
        if kind == "album": cond += " and t.akey=?"; args.append(key); order = "t.disc,t.track,fold(t.title)"
        elif kind == "artist": cond += " and (t.albumartist=? or t.artist=?)"; args += [key, key]
        elif kind == "favs": cond += " and f.track is not null"; order = "f.at desc" if sort == "added" else order
        elif kind == "recent": src += " join (select track,max(at) at from plays group by track) r on r.track=t.id"; order = "r.at desc"; limit = 200
        elif kind == "list": return self.q(f"select {COLS},i.id item from items i join tracks t on t.id=i.track left join favs f on f.track=t.id where i.list=? and {cond} order by i.pos", int(key), *args)
        return self.q(f"select {COLS} from {src} where {cond} order by {order} limit ?", *args, min(int(limit), 20000))
    def albums(self, words="", artist="", sort="artist", genre=""):
        cond, args = self.match(words); order = {"title": "fold(title)", "year": "coalesce(year,0) desc,fold(title)", "added": "added desc"}.get(sort, "fold(artist),coalesce(year,9999),fold(title)")
        if artist: cond += " and (t.albumartist=? or t.artist=?)"; args += [artist, artist]
        if genre: cond += " and t.genre=?"; args.append(genre)
        return self.q(f"select t.akey key,max(t.album) title,max(t.albumartist) artist,min(t.year) year,max(t.art) art,count(*) n,sum(t.duration) secs,max(t.added) added from tracks t where {cond} group by t.akey order by {order}", *args)
    def artists(self, words=""):
        cond, args = self.match(words)
        return self.q(f"select t.albumartist name,count(distinct t.akey) albums,count(*) n,max(t.art) art from tracks t where {cond} group by t.albumartist order by fold(t.albumartist)", *args)
    def genres(self): return [r["genre"] for r in self.q("select genre,count(*) n from tracks where genre<>'' group by genre order by n desc limit 40")]
    def track(self, i): return self.one(f"select {COLS},t.composer,t.words,t.channels,t.size,(select count(*) from plays p where p.track=t.id) plays from {FROM} where t.id=?", int(i))
    def full(self, i):
        t = self.track(i)
        if t: t.pop("words"); t["path"] = t["path"].replace(str(Path.home()), "~", 1)
        return t
    # ---- keeping
    def fav(self, i, on):
        if on: self.x("insert or ignore into favs(track,at) select id,? from tracks where id=?", time.time(), int(i))
        else: self.x("delete from favs where track=?", int(i))
    def played(self, i): self.x("insert into plays(track,at) select id,? from tracks where id=?", time.time(), int(i))
    def lists(self): return self.q("select p.id,p.name,count(t.id) n,coalesce(sum(t.duration),0) secs,max(t.art) art from playlists p left join items i on i.list=p.id left join tracks t on t.id=i.track group by p.id order by fold(p.name)")
    def list_make(self, name, ids=()):
        name = str(name).strip()[:120]
        if not name: raise Problem("A playlist needs a name")
        i = self.x("insert into playlists(name,made) values(?,?)", name, time.time()).lastrowid; self.list_add(i, ids); return i
    def list_name(self, i, name):
        if not str(name).strip(): raise Problem("A playlist needs a name")
        self.x("update playlists set name=? where id=?", str(name).strip()[:120], int(i))
    def list_drop(self, i): self.x("delete from playlists where id=?", int(i))
    def list_add(self, i, ids):
        end = self.one("select coalesce(max(pos),0) p from items where list=?", int(i))["p"]
        for n, t in enumerate(ids, 1): self.x("insert into items(list,track,pos) select ?,id,? from tracks where id=?", int(i), end + n, int(t))
    def list_remove(self, item): self.x("delete from items where id=?", int(item))
    def list_move(self, i, item, to):
        ids = [r["id"] for r in self.q("select id from items where list=? order by pos", int(i))]
        if int(item) not in ids: return
        ids.remove(int(item)); ids.insert(max(0, min(len(ids), int(to))), int(item))
        for n, k in enumerate(ids): self.x("update items set pos=? where id=?", n, k)
    def export(self, i, path):
        rows = self.tracks(kind="list", key=i); p = Path(path).expanduser()
        if p.suffix.lower() not in (".m3u8", ".m3u"): p = p.with_name(p.name + ".m3u8")
        if p.exists(): raise Problem("There is a file with this name already")
        p.write_text("#EXTM3U\n" + "".join(f"#EXTINF:{round(t['duration'] or 0)},{t['artist']} - {t['title']}\n{t['path']}\n" for t in rows)); return str(p)
    def load(self, path):
        p = Path(path); ids = []
        for line in p.read_text(errors="replace").splitlines():
            if line.strip() and not line.startswith("#"):
                r = self.one("select id from tracks where path=?", os.path.realpath(p.parent / line.strip().removeprefix("file://")))
                if r: ids.append(r["id"])
        if not ids: raise Problem("None of its tracks are in your library")
        return self.list_make(p.stem, ids)
    def peaks(self, i):
        t = self.one("select path,mtime from tracks where id=?", int(i))
        if not t: return []
        r = self.one("select v from peaks where track=? and mtime=?", int(i), t["mtime"])
        if r: return json.loads(r["v"])
        ff = subprocess.Popen(["ffmpeg", "-v", "error", "-nostdin", "-i", "file:" + t["path"], "-map", "0:a:0", "-ac", "1", "-ar", "4000", "-f", "f32le", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        try: v = json.loads(subprocess.run([DSP, "peaks", "240"], stdin=ff.stdout, capture_output=True, timeout=60).stdout)
        except (ValueError, subprocess.TimeoutExpired): v = []
        finally: ff.stdout.close(); ff.kill(); ff.wait()
        if v: self.x("insert or replace into peaks(track,mtime,v) select id,?,? from tracks where id=?", t["mtime"], json.dumps(v), int(i))
        return v
