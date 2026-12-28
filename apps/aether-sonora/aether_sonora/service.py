"""The service: owns playback and the library, and answers the windows over a private socket."""
import json, os, re, shutil, signal, socket, subprocess, sys, threading, time, traceback
from concurrent.futures import ThreadPoolExecutor
import gi, requests
from gi.repository import Gio, GLib
from .common import AGENT, BANDS, CACHE, DSP, HOME, RUNTIME, STATE, Conf, Problem, read, write
from . import sound
from .library import Library
from .player import Player
from .mpris import Mpris, Tray
from .spotify import Spotify
from .spotapi import Api
from .words import Words
from .discover import Discover
V = GLib.Variant
SITES = {"youtube": "https://music.youtube.com/search?q=", "apple": "https://music.apple.com/search?term=", "bandcamp": "https://bandcamp.com/search?q=", "spotify": "https://open.spotify.com/search/", "musicbrainz": "https://musicbrainz.org/search?type=artist&query="}

def launch(*argv):
    """Starts a program outside of this service, so that it lives on when the service restarts."""
    own = [] if os.environ.get("AETHER_SONORA_RUNTIME") else ["systemd-run", "--user", "--quiet", "--collect", "--slice=app.slice", "--"]
    subprocess.Popen(own + list(argv), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

class Client:
    def __init__(self, s, conn):
        self.s, self.conn, self.buf, self.out, self.viz, self.writing = s, conn, b"", bytearray(), False, 0; conn.setblocking(False); self.watch = GLib.io_add_watch(conn.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.come)
    def come(self, _f, _c):
        try: d = self.conn.recv(65536)
        except BlockingIOError: return True
        except OSError: d = b""
        if not d: self.s.leave(self); return False
        self.buf += d
        if len(self.buf) > 4 << 20: self.s.leave(self); return False
        while b"\n" in self.buf: line, self.buf = self.buf.split(b"\n", 1); self.s.hear(self, line)
        return True
    def send(self, line, droppable=False):
        if droppable and self.out: return # a slow window misses pictures, it does not fall behind
        self.out += line
        if len(self.out) > 32 << 20: return self.s.leave(self)
        if not self.writing: self.flush()
    def flush(self, *_):
        try: del self.out[:self.conn.send(self.out)]
        except BlockingIOError: pass
        except OSError: self.out.clear()
        if self.out and not self.writing: self.writing = GLib.io_add_watch(self.conn.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_OUT, self.flush)
        elif not self.out and self.writing: self.writing = 0; return False
        return bool(self.out)

class Service:
    def __init__(self):
        self.loop, self.conf, self.clients, self.pool, self.due, self.active, self.nid, self.rev = GLib.MainLoop(), Conf(), [], ThreadPoolExecutor(6), 0, "own", 0, 0
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION); self.speaker = None; self.monitors = {}; self.again = 0
        self.lib = Library(lambda: GLib.idle_add(self.lib_changed)); self.player = Player(self.lib, self.conf, self.change, self.own_started, self.say, self.drawn)
        self.eq = sound.Equalizer(self.conf, self.say); self.mpris = Mpris(self.bus, self.player, self.show); self.tray = Tray(self.bus, self.player, self.show, lambda: self.show("mini"), self.stop_all)
        self.spot = Spotify(self.bus, self.change, self.spot_started); self.api = Api(self.conf, self.change); self.words = Words(self.lib, self.conf); self.disc = Discover(self.conf)
        self.active = read(STATE / "last.json", {}).get("active", "own")
        path = RUNTIME / "aether-sonora.sock"; self.srv = socket.socket(socket.AF_UNIX); 
        try:
            t = socket.socket(socket.AF_UNIX); t.connect(str(path)); sys.exit("Aether Sonora is running already")
        except OSError: path.unlink(missing_ok=True)
        old = os.umask(0o177); self.srv.bind(str(path)); os.umask(old); self.srv.listen(8); self.path = path
        GLib.io_add_watch(self.srv.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_IN, lambda *_: (self.clients.append(Client(self, self.srv.accept()[0])), True)[1])
        self.pool.submit(self.api.load); self.rescan(); self.eq.apply(); GLib.timeout_add_seconds(2, self.slow); GLib.timeout_add_seconds(20, lambda: (self.player.playing and self.player.save(), True)[1]); self.change()
        for s in (signal.SIGTERM, signal.SIGINT): GLib.unix_signal_add(GLib.PRIORITY_HIGH, s, self.end)
    # ---- telling
    def change(self):
        if not self.due: self.due = GLib.timeout_add(25, self.tell)
    def tell(self):
        self.due = 0; self.mpris.update(); own, sp = self.player.state(), self.spot.state()
        # The one that plays is the one shown; if none does, the one that played last
        want = "own" if own["playing"] else "spotify" if sp["playing"] else self.active
        if want == "spotify" and not sp["track"]: want = "own" if own["track"] else want
        if want == "own" and not own["track"] and sp["track"]: want = "spotify"
        if want != self.active: self.active = want; write(STATE / "last.json", json.dumps({"active": want}))
        self.tray.set(self.conf["tray"] and own["track"] is not None)
        self.cast({"type": "state", "active": want, "own": own, "spotify": sp, "account": self.api.state(), "conf": self.conf.v, "eqOn": self.eq.on(), "t": time.time()}); self.speakers(); return False
    def cast(self, m):
        line = json.dumps(m, ensure_ascii=False).encode() + b"\n"
        for c in list(self.clients): c.send(line)
    def say(self, text): self.cast({"type": "note", "text": text}); print(text, file=sys.stderr); return False
    def lib_changed(self): self.rev += 1; self.player.refresh(); self.cast({"type": "library", "rev": self.rev, "count": self.lib.count(), "scan": self.lib.scan_state}); self.change(); return False
    def show(self, what="open"): launch(str(HOME / ".local/bin/aether-sonora"), what)
    def slow(self):
        if self.eq.watch(): self.change()
        return True
    # ---- one player at a time: Spotify's sound is never mixed with other music
    def own_started(self, t, again=False):
        if self.spot.playing():
            try: self.spot.do("pause")
            except Problem: pass
        if not again: self.tell_new(t)
    def spot_started(self, t, again=False):
        if self.player.playing: self.player.pause()
    def tell_new(self, t):
        if not self.conf["notify"] or any(getattr(c, "looking", False) for c in self.clients): return
        esc = lambda s: s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"); h = {"transient": V("b", True), "suppress-sound": V("b", True), "desktop-entry": V("s", "aether-sonora"), "category": V("s", "x-music.track"), "urgency": V("y", 0)}
        if t["art"]: h["image-path"] = V("s", t["art"])
        def got(b, r):
            try: self.nid = b.call_finish(r).unpack()[0]
            except GLib.Error: pass
        self.bus.call("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify", V("(susssasa{sv}i)", ("Aether Sonora", self.nid, "aether-sonora", t["title"], esc(t["artist"] + "\n" + t["album"]), [], h, 4000)), None, 0, 3000, None, got)
    # ---- pictures of the sound
    def drawn(self, line):
        for c in self.clients:
            if c.viz: c.send(line, True)
        return False
    def speakers(self):
        """What the visualizer looks at. While Spotify plays nothing is measured: its rules forbid
        analysing its music and tying pictures to it, and the app hands out no sound data either."""
        want = any(c.viz for c in self.clients); spot = self.spot.playing(); out = want and self.conf["vizSource"] == "speakers" and not spot; self.player.draw(want and self.conf["vizSource"] == "music" and self.player.playing)
        if out and not self.speaker:
            rec = subprocess.Popen(["pw-record", "--raw", "-P", "{ stream.aether-capture.sink=true node.name=aether-sonora-view }", "--rate", "48000", "--channels", "2", "--format", "f32", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL); v = subprocess.Popen([DSP, "viz"], stdin=rec.stdout, stdout=subprocess.PIPE); rec.stdout.close(); self.speaker = (rec, v)
            def lines():
                for l in v.stdout: GLib.idle_add(self.drawn, l, priority=GLib.PRIORITY_DEFAULT)
            threading.Thread(target=lines, daemon=True).start()
        elif not out and self.speaker:
            for p in self.speaker: p.kill(); p.wait()
            self.speaker = None
    # ---- folders
    def rescan(self): threading.Thread(target=self.scan, daemon=True).start()
    def scan(self):
        try: self.lib.scan(lambda: self.conf["folders"])
        except Exception: traceback.print_exc()
        dirs = [b for f in self.conf["folders"] if os.path.isdir(f) for b, d, _ in os.walk(f) if not d.sort()][:4000]; GLib.idle_add(self.watch, dirs)
    def watch(self, dirs):
        self.player.gone()
        for d in set(self.monitors) - set(dirs): self.monitors.pop(d).cancel()
        for d in dirs:
            if d not in self.monitors:
                try: m = Gio.File.new_for_path(d).monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, None); m.connect("changed", self.touched); self.monitors[d] = m
                except GLib.Error: break
        return False
    def touched(self, _m, _f, _o, kind):
        if kind == Gio.FileMonitorEvent.CHANGED: return # CHANGES_DONE follows when writing has ended
        if self.again: GLib.source_remove(self.again)
        def go(): self.again = 0; self.rescan(); return False
        self.again = GLib.timeout_add(2500, go)
    # ---- hearing
    def leave(self, c):
        if c not in self.clients: return
        self.clients.remove(c); GLib.source_remove(c.watch)
        if c.writing: GLib.source_remove(c.writing)
        c.conn.close(); self.speakers()
    def hear(self, c, line):
        try: m = json.loads(line); do, a, i = str(m["do"]), m.get("args") or {}, m.get("id")
        except (ValueError, KeyError, TypeError, AttributeError): return
        def answer(ok, v):
            if c in self.clients and i is not None: c.send(json.dumps({"type": "reply", "id": i, "ok": ok, ("data" if ok else "error"): v}, ensure_ascii=False).encode() + b"\n")
            elif not ok: self.say(v)
            return False
        def run(f):
            try: return True, f()
            except Problem as e: return False, str(e)
            except (KeyError, TypeError, ValueError) as e: traceback.print_exc(); return False, "That request was not understood"
            except Exception as e: traceback.print_exc(); return False, "Something went wrong: " + str(e)[:200]
        if f := getattr(self, "now_" + do, None): answer(*run(lambda: f(c, a)))
        elif f := getattr(self, "far_" + do, None): self.pool.submit(lambda: GLib.idle_add(lambda r: answer(*r), run(lambda: f(a)), priority=GLib.PRIORITY_DEFAULT))
        else: answer(False, "Unknown request")
    # quick ones
    def now_hello(self, c, a): self.lib_changed(); return {"bands": BANDS, "presets": sound.PRESETS, "home": str(HOME)}
    def now_viz(self, c, a): c.viz = bool(a["on"]); self.speakers(); self.change()
    def now_looking(self, c, a): c.looking = bool(a["on"])
    def now_set(self, c, a):
        k, v = a["key"], a["value"]
        if k == "folders":
            if isinstance(v, list) and any(os.path.realpath(p) in ("/", "/usr", "/proc", "/sys", str(HOME)) for p in v if isinstance(p, str)): raise Problem("Choose a folder with music, not the whole disk or home folder")
        if k == "spotifyClient" and v != self.conf[k]: self.api.forget()
        self.conf.set(k, v)
        if k == "folders": self.rescan()
        elif k in ("eq", "eqGains"): self.eq.apply()
        elif k == "volume": self.player.set_volume(v)
        elif k == "levelled": self.player.refeed()
        self.change()
    def now_play(self, c, a): self.player.play(a["ids"], a.get("start", 0), a.get("shuffle"))
    def now_add(self, c, a): self.player.add(a["ids"], bool(a.get("next")))
    def now_queue(self, c, a): return self.player.upcoming()
    def now_jump(self, c, a): self.player.jump(a["at"])
    def now_drop(self, c, a): self.player.drop(a["at"])
    def now_move(self, c, a): self.player.move(a["from"], a["to"])
    def now_clear(self, c, a): self.player.clear()
    def now_control(self, c, a):
        """One set of buttons for whichever player is shown."""
        w, x, who = a["what"], a.get("value"), a.get("who") or self.active; p = self.player
        if who == "spotify": return self.spot.do(w, x)
        {"toggle": p.toggle, "play": p.resume, "pause": p.pause, "next": lambda: p.skip(1), "previous": lambda: p.skip(-1), "seek": lambda: p.seek(x), "volume": lambda: p.set_volume(x), "shuffle": lambda: p.set_shuffle(bool(x)), "repeat": lambda: p.set_repeat(x)}[w]()
    def now_fav(self, c, a): self.lib.fav(a["id"], bool(a["on"])); self.lib_changed()
    def now_lists(self, c, a): return self.lib.lists()
    def now_listMake(self, c, a): r = self.lib.list_make(a["name"], a.get("ids", [])); self.lib_changed(); return r
    def now_listName(self, c, a): self.lib.list_name(a["list"], a["name"]); self.lib_changed()
    def now_listDrop(self, c, a): self.lib.list_drop(a["list"]); self.lib_changed()
    def now_listAdd(self, c, a): self.lib.list_add(a["list"], a["ids"]); self.lib_changed()
    def now_listRemove(self, c, a): self.lib.list_remove(a["item"]); self.lib_changed()
    def now_listMove(self, c, a): self.lib.list_move(a["list"], a["item"], a["to"]); self.lib_changed()
    def now_rescan(self, c, a): self.rescan()
    def now_forgetPlays(self, c, a): self.lib.x("delete from plays"); self.lib_changed()
    def now_open(self, c, a):
        """Opens a page in the browser, or the search page of a music service."""
        if a.get("site"): u = SITES[a["site"]] + GLib.uri_escape_string(str(a["words"])[:200], None, True)
        else:
            u = str(a["url"])
            if not re.match(r"https://[\w.-]+(/|$)", u): raise Problem("That address is not opened")
        self.browse(u)
    def now_startSpotify(self, c, a):
        app = Gio.DesktopAppInfo
        for n in ("spotify.desktop", "spotify-launcher.desktop", "com.spotify.Client.desktop"):
            try: app.new(n)
            except TypeError: continue
            return launch("gtk-launch", n)
        raise Problem("Spotify is not installed")
    def now_spotifySignOut(self, c, a): self.api.forget()
    def now_spotifyCancel(self, c, a): self.api.cancel()
    def now_reveal(self, c, a):
        t = self.lib.track(a["id"])
        if t: self.bus.call("org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1", "ShowItems", V("(ass)", ([GLib.filename_to_uri(t["path"], None)], "")), None, 0, 10000, None, None)
    def browse(self, u): launch("xdg-open", u)
    # slow ones, in a worker
    def far_tracks(self, a): return self.lib.tracks(**{k: a[k] for k in ("words", "kind", "key", "sort", "genre", "limit") if k in a})
    def far_albums(self, a): return self.lib.albums(**{k: a[k] for k in ("words", "artist", "sort", "genre") if k in a})
    def far_artists(self, a): return self.lib.artists(a.get("words", ""))
    def far_genres(self, a): return self.lib.genres()
    def far_track(self, a): return self.lib.full(a["id"])
    def far_peaks(self, a): return self.lib.peaks(a["id"])
    def far_lyrics(self, a): return self.words.find(a["id"], bool(a.get("fresh")))
    def far_export(self, a): return self.lib.export(a["list"], a["path"])
    def far_import(self, a): r = self.lib.load(a["path"]); GLib.idle_add(self.lib_changed); return r
    def far_find(self, a): return self.disc.search(a["words"], a["kind"])
    def far_artist(self, a): return self.disc.artist(a["id"])
    def far_similar(self, a): return self.disc.similar(a["id"])
    def far_album(self, a): return self.disc.album(a["id"])
    def far_credits(self, a): return self.disc.credits(a["id"])
    def far_spotifySignIn(self, a): self.api.login(self.browse)
    def far_spotify(self, a):
        if a["what"] == "play" and self.player.playing: GLib.idle_add(self.player.pause)
        return self.api.request(a["what"], a.get("value"))
    def far_spotArt(self, a):
        """Spotify's cover for the moment it is shown: only the last few are kept, and none after the service ends."""
        u = str(a["url"]); m = re.fullmatch(r"https://i\.scdn\.co/image/([0-9a-f]{20,60})", u)
        if not m: raise Problem("No cover")
        d = CACHE / "now"; f = d / (m[1] + ".jpg")
        if not f.exists():
            try: r = requests.get(u, headers={"User-Agent": AGENT}, timeout=10)
            except requests.RequestException: raise Problem("The cover could not be loaded")
            if r.status_code != 200 or len(r.content) > 5 << 20 or r.content[:2] != b"\xff\xd8": raise Problem("No cover")
            d.mkdir(parents=True, exist_ok=True, mode=0o700); t = d / (m[1] + ".part"); t.write_bytes(r.content); t.replace(f)
            for o in sorted(d.glob("*.jpg"), key=lambda x: -x.stat().st_mtime)[3:]: o.unlink(missing_ok=True)
        return str(f)
    def far_routes(self, a):
        r, own = sound.routes(), sound.find("aether-sonora")
        if own and self.player.target: r[own] = self.player.target
        return r
    def far_route(self, a):
        # Our own stream is made anew at every jump, so the player remembers its device itself
        if str(a["node"]) == sound.find("aether-sonora"): sound.check(a.get("target")); GLib.idle_add(lambda: self.player.route(a.get("target")))
        else: sound.route(a["node"], a.get("target"))
    def far_pick(self, a):
        """The desktop's own window to choose a folder or a file."""
        o = {"folder": ["--directory", "--title=Choose a music folder"], "playlist": ["--title=Choose a playlist", "--file-filter=Playlists | *.m3u *.m3u8"], "save": ["--save", "--title=Save the playlist", "--filename=" + re.sub(r"[/\0]", "-", str(a.get("name", "Playlist"))) + ".m3u8"]}[a["what"]]
        return subprocess.run(["zenity", "--file-selection", *o], capture_output=True, text=True).stdout.rstrip("\n")
    # ---- ending
    def stop_all(self): self.player.pause(); self.player.save(); self.cast({"type": "bye"})
    def end(self): shutil.rmtree(CACHE / "now", ignore_errors=True); self.player.save(); self.player.close(); self.player.draw(False); self.eq.stop(); self.path.unlink(missing_ok=True); self.loop.quit(); return False

def main():
    s = Service(); s.loop.run(); os._exit(0)
