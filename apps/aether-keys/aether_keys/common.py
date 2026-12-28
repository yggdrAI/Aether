"""Paths and small helpers. Everything hangs off $HOME, so tests can run in a scratch home."""
import hashlib, json, os, shutil, subprocess, tempfile, time
from pathlib import Path

HOME = Path(os.environ["HOME"])
CONFIG = HOME / ".config/aether-keys"            # state.json (yours) and changes.lua (made from it for Hyprland)
DATA = HOME / ".local/share/aether-keys"
STATE = HOME / ".local/state/aether-keys"        # history
CACHE = HOME / ".cache/aether-keys"
BACKUPS = DATA / "backups"
HYPR = HOME / ".config/hypr"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))


class Problem(Exception):
    """Something to tell the user, in plain words. info goes to the window with it."""
    def __init__(self, text, **info):
        super().__init__(text)
        self.info = info


def run(*cmd, timeout=10, env=None, text=None):
    try:
        r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, timeout=timeout, input=text, env=env)
        return r.returncode, r.stdout, r.stderr
    except (OSError, subprocess.TimeoutExpired) as e:
        return 127, "", str(e)


def write(path, text):
    """Whole or not at all: a crash never leaves half a file. A symlink keeps pointing where it did."""
    path = Path(path).resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix="." + path.name)
    try:
        with os.fdopen(fd, "w") as f:
            f.write(text); f.flush(); os.fsync(f.fileno())
        os.chmod(tmp, path.stat().st_mode & 0o777 if path.exists() else 0o644)
        os.replace(tmp, path)
    except BaseException:
        Path(tmp).unlink(missing_ok=True); raise


def load(path, other):
    try: return json.loads(Path(path).read_text())
    except (OSError, ValueError): return other


def short(path): return str(path).replace(str(HOME), "~", 1)
def digest(path): return hashlib.sha256(Path(path).read_bytes()).hexdigest()[:20]
def which(name): return shutil.which(os.path.expanduser(name.replace("$HOME", str(HOME))))
def now(): return int(time.time())
