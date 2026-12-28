"""Paths, settings and small helpers shared by all parts."""
import json, os, tempfile
from pathlib import Path

HOME = Path.home()
def _xdg(k, d): return Path(os.environ.get(k) or HOME / d)
CONFIG = _xdg("XDG_CONFIG_HOME", ".config") / "aether-sonora"
STATE = _xdg("XDG_STATE_HOME", ".local/state") / "aether-sonora"
CACHE = _xdg("XDG_CACHE_HOME", ".cache") / "aether-sonora"
RUNTIME = Path(os.environ.get("AETHER_SONORA_RUNTIME") or os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
HERE = Path(__file__).resolve().parent.parent
DSP = HERE / "aether-sonora-dsp"
AGENT = "AetherSonora/1.0"

class Problem(Exception):
    """Something the person should read; anything else is a fault and goes to the log."""

def write(path, text, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, tmp = tempfile.mkstemp(dir=path.parent); 
    try:
        with os.fdopen(fd, "w") as f: f.write(text)
        os.chmod(tmp, mode); os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp); raise

def read(path, default):
    try: v = json.loads(path.read_text())
    except (OSError, ValueError): return default
    return v if isinstance(v, type(default)) else default

BANDS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
# name: (normal value, test)
KEYS = {
    "folders": (None, lambda v: isinstance(v, list) and len(v) <= 30 and all(isinstance(p, str) and p.startswith("/") for p in v)),
    "volume": (0.8, lambda v: isinstance(v, (int, float)) and 0 <= v <= 1),
    "levelled": (False, lambda v: isinstance(v, bool)),          # ReplayGain tags even out loudness
    "notify": (True, lambda v: isinstance(v, bool)),
    "history": (True, lambda v: isinstance(v, bool)),
    "lyricsOnline": (False, lambda v: isinstance(v, bool)),      # LRCLIB, for your own files only
    "discover": (True, lambda v: isinstance(v, bool)),           # MusicBrainz and ListenBrainz
    "bar": (True, lambda v: isinstance(v, bool)),                # small player in the status bar
    "tray": (True, lambda v: isinstance(v, bool)),
    "lock": (True, lambda v: isinstance(v, bool)),               # title on the lock screen
    "miniTop": (True, lambda v: isinstance(v, bool)),
    "miniSize": ([400, 104], lambda v: isinstance(v, list) and len(v) == 2 and all(isinstance(x, int) and 80 <= x <= 4000 for x in v)),
    "miniClear": (False, lambda v: isinstance(v, bool)),
    "viz": ("bars", lambda v: v in ("wave", "bars", "circle", "minimal", "immersive")),
    "vizSource": ("music", lambda v: v in ("music", "speakers")),
    "eq": (False, lambda v: isinstance(v, bool)),
    "eqGains": ([0.0] * 10, lambda v: isinstance(v, list) and len(v) == 10 and all(isinstance(g, (int, float)) and -12 <= g <= 12 for g in v)),
    "eqName": ("Flat", lambda v: isinstance(v, str) and len(v) <= 40),
    "spotifyClient": ("", lambda v: isinstance(v, str) and (v == "" or len(v) == 32 and all(c in "0123456789abcdef" for c in v))),
    "albumSort": ("artist", lambda v: v in ("artist", "title", "year", "added")),
    "trackSort": ("artist", lambda v: v in ("artist", "title", "album", "year", "added", "duration", "plays")),
}
class Conf:
    file = CONFIG / "config.json"
    def __init__(self):
        got = read(self.file, {}); self.v = {}
        for k, (normal, ok) in KEYS.items():
            v = got.get(k, normal); self.v[k] = v if v is not None and ok(v) else normal
        if self.v["folders"] is None: self.v["folders"] = [music_dir()]
        if not self.file.exists(): self.save() # the status bar and the lock screen read it too
    def __getitem__(self, k): return self.v[k]
    def set(self, k, v):
        if k not in KEYS or not KEYS[k][1](v): raise Problem("That is not a possible setting")
        self.v[k] = v; self.save()
    def save(self): write(self.file, json.dumps(self.v, indent=2) + "\n")

def music_dir():
    try:
        for line in (_xdg("XDG_CONFIG_HOME", ".config") / "user-dirs.dirs").read_text().splitlines():
            if line.startswith("XDG_MUSIC_DIR="):
                p = line.split("=", 1)[1].strip().strip('"').replace("$HOME", str(HOME))
                if p.rstrip("/") != str(HOME): return p
    except OSError: pass
    return str(HOME / "Music")
