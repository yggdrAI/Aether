"""The Spotify app on this computer, through MPRIS. No account, no login and no sound data are involved:
it can only do what the app itself offers over D-Bus, and the state shown is always what the app reports."""
import re, time
from gi.repository import Gio, GLib
from .common import Problem
V = GLib.Variant
NAME, PATH, PL = "org.mpris.MediaPlayer2.spotify", "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player"
URI = re.compile(r"spotify:(track|album|artist|playlist|episode|show):[A-Za-z0-9]{10,40}(\?[\w=&-]*)?")
def uri(s):
    """Accepts a link from Spotify's own share menu as well."""
    s = str(s).strip(); m = re.match(r"https://open\.spotify\.com/(?:intl-\w+/)?(track|album|artist|playlist|episode|show)/([A-Za-z0-9]{10,40})", s)
    s = f"spotify:{m[1]}:{m[2]}" if m else s
    if not URI.fullmatch(s): raise Problem("That is not a Spotify link")
    return s

class Spotify:
    def __init__(self, bus, changed, started):
        self.bus, self.changed, self.started, self.owner, self.v, self.pos, self.at, self.key = bus, changed, started, "", {}, 0.0, 0.0, None
        Gio.bus_watch_name_on_connection(bus, NAME, 0, self.come, self.leave)
        bus.signal_subscribe(None, "org.freedesktop.DBus.Properties", "PropertiesChanged", PATH, PL, 0, self.signal); bus.signal_subscribe(None, PL, "Seeked", PATH, None, 0, self.seeked)
    def come(self, _b, _n, owner): self.owner = owner; self.fetch()
    def leave(self, *_): self.owner, self.v, self.key = "", {}, None; self.changed()
    def fetch(self):
        def got(b, r):
            try: self.take(b.call_finish(r).unpack()[0], True)
            except GLib.Error: pass
        if self.owner: self.bus.call(NAME, PATH, "org.freedesktop.DBus.Properties", "GetAll", V("(s)", (PL,)), None, 0, 3000, None, got)
    def signal(self, _c, sender, _p, _i, _m, args):
        if sender == self.owner: self.take(args.unpack()[1])
    def seeked(self, _c, sender, _p, _i, _m, args):
        if sender == self.owner: self.pos, self.at = args.unpack()[0] / 1e6, time.monotonic(); self.changed()
    def take(self, v, first=False):
        was = self.playing(); here = self.position(); self.v.update(v)
        if "Position" in v: self.pos, self.at = v["Position"] / 1e6, time.monotonic()
        else: self.pos, self.at = here, time.monotonic()
        key = self.meta("mpris:trackid", "")
        if key != self.key: self.key = key; self.pos = 0.0 if not first else self.pos; new = True
        else: new = False
        self.changed()
        if self.playing() and (new or not was) and not first: self.started(self.state()["track"], not new)
        if not first and ("Metadata" in v or "PlaybackStatus" in v): GLib.timeout_add(350, self.where) # the app does not send the place itself
    def where(self):
        def got(b, r):
            try: p = b.call_finish(r).unpack()[0] / 1e6
            except GLib.Error: return
            if abs(p - self.position()) > 0.7: self.pos, self.at = p, time.monotonic(); self.changed()
            else: self.pos, self.at = p, time.monotonic()
        if self.owner: self.bus.call(NAME, PATH, "org.freedesktop.DBus.Properties", "Get", V("(ss)", (PL, "Position")), None, 0, 2000, None, got)
        return False
    def meta(self, k, normal=None): return (self.v.get("Metadata") or {}).get(k, normal)
    def playing(self): return self.v.get("PlaybackStatus") == "Playing"
    def position(self): return self.pos + (time.monotonic() - self.at if self.playing() else 0)
    def state(self):
        if not self.owner: return {"there": False, "playing": False, "track": None}
        title = self.meta("xesam:title", ""); art = self.meta("mpris:artUrl", "").replace("https://open.spotify.com/image/", "https://i.scdn.co/image/"); link = self.meta("xesam:url", ""); tid = str(self.meta("mpris:trackid", ""))
        t = {"title": title, "artist": ", ".join(self.meta("xesam:artist", []) or []), "album": self.meta("xesam:album", ""), "albumartist": ", ".join(self.meta("xesam:albumArtist", []) or []), "track": self.meta("xesam:trackNumber"), "disc": self.meta("xesam:discNumber"),
             "duration": (self.meta("mpris:length", 0) or 0) / 1e6, "art": art if art.startswith("https://i.scdn.co/") else "", "link": link if link.startswith("https://open.spotify.com/") else "", "uri": tid.replace("/com/spotify/", "spotify:").replace("/", ":") if tid.startswith("/com/spotify/") else tid} if title else None
        return {"there": True, "playing": self.playing(), "track": t, "pos": self.position(), "volume": self.v.get("Volume", 1.0), "shuffle": self.v.get("Shuffle", False), "repeat": {"Track": "one", "Playlist": "all"}.get(self.v.get("LoopStatus"), "none"), "canSeek": self.v.get("CanSeek", False), "canNext": self.v.get("CanGoNext", False), "canPrevious": self.v.get("CanGoPrevious", False)}
    def call(self, method, sig=None, *a):
        if not self.owner: raise Problem("Spotify is not running")
        self.bus.call(NAME, PATH, PL, method, V(sig, a) if sig else None, None, 0, 4000, None, lambda b, r: self.done(b, r))
    def done(self, b, r):
        try: b.call_finish(r)
        except GLib.Error: pass
        GLib.timeout_add(250, lambda: (self.fetch(), False)[1]) # shows what really happened
    def set(self, name, v):
        if not self.owner: raise Problem("Spotify is not running")
        self.bus.call(NAME, PATH, "org.freedesktop.DBus.Properties", "Set", V("(ssv)", (PL, name, v)), None, 0, 4000, None, lambda b, r: self.done(b, r))
    def do(self, what, x=None):
        if what == "toggle": self.call("PlayPause")
        elif what == "play": self.call("Play")
        elif what == "pause": self.call("Pause")
        elif what == "next": self.call("Next")
        elif what == "previous": self.call("Previous")
        elif what == "seek": self.call("SetPosition", "(ox)", self.path(), int(max(0, float(x)) * 1e6)); self.pos, self.at = max(0.0, float(x)), time.monotonic(); self.changed()
        elif what == "volume": self.set("Volume", V("d", max(0.0, min(1.0, float(x)))))
        elif what == "shuffle": self.set("Shuffle", V("b", bool(x)))
        elif what == "repeat": self.set("LoopStatus", V("s", {"one": "Track", "all": "Playlist"}.get(x, "None")))
        elif what == "open": self.call("OpenUri", "(s)", uri(x))
        elif what == "raise": self.bus.call(NAME, PATH, "org.mpris.MediaPlayer2", "Raise", None, None, 0, 2000, None, None)
        else: raise Problem("Unknown request")
    def path(self): p = str(self.meta("mpris:trackid", "")); return p if p.startswith("/") else "/org/mpris/MediaPlayer2/TrackList/NoTrack"
