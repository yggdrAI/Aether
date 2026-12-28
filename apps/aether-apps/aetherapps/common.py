"""Paths, settings and small helpers shared by every module."""
import json, os, re, subprocess, tempfile, threading, time
from pathlib import Path

HOME = Path(os.environ["HOME"])
def _xdg(var, default): return Path(os.environ.get(var) or HOME / default)
CONFIG = _xdg("XDG_CONFIG_HOME", ".config") / "aether-apps"
SHELL = _xdg("XDG_CONFIG_HOME", ".config") / "aether-shell"
DATA_HOME = _xdg("XDG_DATA_HOME", ".local/share")
DATA = DATA_HOME / "aether-apps"
STATE = _xdg("XDG_STATE_HOME", ".local/state") / "aether-apps"
CACHE = _xdg("XDG_CACHE_HOME", ".cache") / "aether-apps"
USER_APPS = DATA_HOME / "applications"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
for d in (CONFIG, DATA, STATE, STATE / "logs", CACHE): d.mkdir(parents=True, exist_ok=True)

# Tests point these at a scratch root; normally pacman reads its own configuration
PACMAN_CONF = os.environ.get("AETHER_APPS_PACMAN_CONF") or os.environ.get("MONO_APPS_PACMAN_CONF", "")
PRIV = json.loads(os.environ.get("AETHER_APPS_PRIV") or os.environ.get("MONO_APPS_PRIV", "null")) or ["/usr/bin/pkexec", "--disable-internal-agent"]
CONF_ARGS = ["--config", PACMAN_CONF] if PACMAN_CONF else []
CLEAN_ENV = {k: v for k, v in os.environ.items() if k not in ("MALLOC_CONF", "__EGL_VENDOR_LIBRARY_FILENAMES", "LISTEN_FDS", "LISTEN_PID", "LISTEN_FDNAMES", "PYTHONPATH", "NOTIFY_SOCKET")}
C_ENV = {**CLEAN_ENV, "LC_ALL": "C.UTF-8", "LANGUAGE": "C"}


class Problem(Exception):
    """An error with a message meant for the user."""


def run(argv, timeout=60, check=False, env=None, cwd=None, text=None):
    """Run a program (never through a shell) and return (status, stdout, stderr)."""
    try:
        p = subprocess.run([str(a) for a in argv], capture_output=True, text=True, errors="replace", timeout=timeout, env=env or C_ENV, cwd=cwd, input=text, stdin=None if text is not None else subprocess.DEVNULL)
    except FileNotFoundError: raise Problem(f"{argv[0]} is not installed")
    except subprocess.TimeoutExpired: raise Problem(f"{Path(str(argv[0])).name} did not answer within {timeout} seconds")
    if check and p.returncode: raise Problem((p.stderr or p.stdout).strip()[-600:] or f"{argv[0]} failed")
    return p.returncode, p.stdout, p.stderr


def which(name):
    for d in (os.environ.get("PATH") or "/usr/bin").split(":"):
        p = Path(d) / name
        if p.is_file() and os.access(p, os.X_OK): return str(p)
    return ""


def write(path, text, mode=None):
    """Atomic write: readers see the old or the new file, never half of one."""
    path = Path(path); path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix="." + path.name)
    try:
        with os.fdopen(fd, "wb" if isinstance(text, bytes) else "w") as f: f.write(text)
        os.chmod(tmp, mode or (path.stat().st_mode & 0o777 if path.exists() else 0o644))
        os.replace(tmp, path)
    except BaseException:
        Path(tmp).unlink(missing_ok=True); raise


def load(path, default):
    try: return json.loads(Path(path).read_text())
    except FileNotFoundError: return default
    except ValueError: raise Problem(f"{path} is not valid JSON. Fix or remove it; nothing was changed.")


def save(path, data): write(path, json.dumps(data, indent=2, ensure_ascii=False) + "\n")


DEFAULTS = {
    "source": "repo",            # preferred when an app exists in several places: repo, flatpak, aur
    "check": "daily",            # daily, weekly, never
    "notify": {"updates": True, "security": True, "finished": True, "failed": True, "restart": True},
    "notifyEvery": "changes",    # changes: only when the list grows; always: at every check
    "keepVersions": 2,           # package versions kept by a cache clean
    "aur": {"enabled": True, "helper": "auto", "votes": True},
    "ratings": True, "screenshots": True, "security": True, "news": True,
    "logDays": 90,
    "view": "grid",
    "appimageDirs": ["~/Applications", "~/AppImages", "~/Downloads", "~/.local/bin", "~/Desktop", "/opt"],
}
_lock = threading.RLock()

def settings():
    got = load(CONFIG / "config.json", {})
    out = json.loads(json.dumps(DEFAULTS))
    for k, v in got.items():
        if isinstance(out.get(k), dict) and isinstance(v, dict): out[k].update(v)
        elif k in out: out[k] = v
    return out

def set_setting(path, value):
    with _lock:
        s = settings(); at = s; *head, last = path.split(".")
        for k in head: at = at.get(k, {})
        if last not in at or type(at[last]) is not type(value): raise Problem(f"Unknown setting: {path}")
        at[last] = value; save(CONFIG / "config.json", s)
    return s


PKG = re.compile(r"^[A-Za-z0-9@_+][A-Za-z0-9@._+-]*$")
def names(values):
    """Package names from the interface. Anything that could be read as an option is refused."""
    values = list(dict.fromkeys(values))
    if not values: raise Problem("Nothing was selected")
    for v in values:
        if not isinstance(v, str) or not PKG.match(v): raise Problem(f"Not a package name: {v!r}")
    return values


def size(n):
    n = float(n or 0)
    for u in ("B", "KB", "MB", "GB", "TB"):
        if abs(n) < 1000 or u == "TB": return f"{n:.0f} {u}" if u in ("B", "KB") or n >= 100 else f"{n:.1f} {u}"
        n /= 1000


_cached = {}
def cached(key, stamp, make):
    """Keep make()'s result until the stamp changes."""
    with _lock:
        hit = _cached.get(key)
        if hit and hit[0] == stamp: return hit[1]
        v = make(); _cached[key] = (stamp, v); return v

def forget(*keys):
    with _lock:
        for k in list(_cached):
            if not keys or k in keys: del _cached[k]


def fetch(url, age=0, limit=60_000_000, timeout=20, binary=False):
    """Download over HTTPS with a disk cache. A stale copy is better than an error."""
    import hashlib, urllib.request, urllib.error
    if not url.startswith("https://"): raise Problem("Only HTTPS downloads are allowed")
    f = CACHE / "http" / hashlib.sha256(url.encode()).hexdigest()[:32]
    if age and f.exists() and time.time() - f.stat().st_mtime < age: data = f.read_bytes()
    else:
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) package-manager", "Accept-Encoding": "gzip"}), timeout=timeout) as r:
                data = r.read(limit)
                if r.headers.get("Content-Encoding") == "gzip": import zlib; data = zlib.decompressobj(31).decompress(data, limit)
            if age: write(f, data)
        except urllib.error.HTTPError as e:
            if e.code == 404: raise Problem("Not found on the server")
            if age and f.exists(): data = f.read_bytes()
            else: raise Problem(f"The server answered with error {e.code}")
        except (OSError, ValueError) as e:
            if age and f.exists(): data = f.read_bytes()
            else: raise Problem(f"Could not reach {url.split('/')[2]}. Check your internet connection. ({getattr(e, 'reason', e)})")
    return data if binary else data.decode("utf-8", "replace")
