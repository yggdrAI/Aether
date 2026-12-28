"""The queue. One operation at a time, each exactly as reviewed, with progress, a log and a record."""
import codecs, fcntl, json, os, pty, re, secrets, signal, struct, subprocess, termios, threading, time
from pathlib import Path
from . import alpm
from .common import C_ENV, PRIV, STATE, Problem, forget, run, settings, which

LOGS, RECORD = STATE / "logs", STATE / "history.jsonl"
listeners = []     # called with (event, data)
plans = {}         # token -> plan waiting for approval
queue, _cv = [], threading.Condition()
def emit(event, data=None):
    for f in list(listeners): f(event, data)

def step(label, argv, root=False, cwd=None, env=None, ok=(0,)): return {"label": label, "argv": argv, "root": root, "cwd": cwd, "env": env or {}, "ok": ok}
def pacman(*args): return ["/usr/bin/pacman", *alpm.CONF_ARGS, *args]
def shown(s):
    a = s["argv"]() if callable(s["argv"]) and s.get("static") else s["argv"]
    if callable(a): return s["label"]
    t = " ".join(x if re.fullmatch(r"[\w@%+=:,./-]+", x) else "'" + x + "'" for x in map(str, a)); return ("(administrator) " if s["root"] else "") + t

def plan(kind, title, steps, items=(), verb="Continue", warnings=(), blocked="", phrase="", facts=(), extra=None, verify=None, after=None, danger=False):
    """Register an operation for review. Only a registered plan can ever be run."""
    now = time.time()
    for t in [t for t, p in plans.items() if now - p["made"] > 1800]: del plans[t]
    token = secrets.token_hex(8)
    p = {"token": token, "kind": kind, "title": title, "verb": verb, "items": list(items), "warnings": [{"level": l, "text": t} for l, t in warnings], "blocked": blocked, "phrase": phrase, "facts": [list(f) for f in facts],
         "danger": danger or bool(phrase), "commands": [shown(s) for s in steps], "extra": extra or {}}
    if not blocked: plans[token] = {"made": now, "steps": steps, "public": p, "verify": verify, "after": after}
    return p

class Job:
    def __init__(self, p):
        q = p["public"]; self.p = p; self.id = f"{int(time.time() * 1000)}"; self.kind, self.title = q["kind"], q["title"]
        self.names = [i["name"] for i in q["items"]][:400]; self.state, self.phase, self.current = "queued", "Waiting", ""; self.done = self.total = 0; self.progress = 0.0; self.error = self.hint = ""
        self.queued, self.started, self.finished = time.time(), 0, 0; self.log = LOGS / f"{self.id}.log"; self.tail = []; self.fd = self.proc = None; self.stop = False; self.downloads = False; self._last = 0
    def public(self): return {k: getattr(self, k) for k in ("id", "kind", "title", "state", "phase", "current", "done", "total", "progress", "error", "hint", "queued", "started", "finished", "tail")} | {"names": self.names[:40], "log": str(self.log), "canCancel": self.can_cancel()}
    # Once files are being replaced, stopping would leave the system half changed
    def can_cancel(self): return self.state == "queued" or self.state == "running" and self.phase in ("Waiting", "Authentication", "Preparing", "Downloading", "Building")
    def tell(self, force=False):
        if force or time.time() - self._last > 0.12: self._last = time.time(); emit("job", self.public())

ANSI = re.compile(r"\x1b(\[[0-9;?]*[ -/]*[@-~]|\][^\x07]*\x07|[()][A-Z0-9])")
ACT = re.compile(r"^\((\d+)/(\d+)\) (installing|upgrading|reinstalling|downgrading|removing) (\S+)")
CHECK = re.compile(r"^\((\d+)/(\d+)\) (checking|loading)")
TOTAL = re.compile(r"^\s*Total\s*\(\s*(\d+)/(\d+)\)"); PCT = re.compile(r"(\d{1,3})%\s*$"); DOWN = re.compile(r"^\s*(\S+?)(?:-[^-]+-[^-]+-(?:x86_64\w*|any))?\s+[\d.]+ [KMG]?i?B\b")
FLAT = re.compile(r"(Installing|Updating|Uninstalling)(?: (\d+)/(\d+))?.*?(\d{1,3})%"); HOOK = re.compile(r"^\((\d+)/(\d+)\) (?!checking|loading|installing|upgrading|removing)")

def _read(j, line):
    pct = int(m[1]) if (m := PCT.search(line)) else None
    if m := ACT.match(line):
        j.phase = {"removing": "Removing"}.get(m[3], "Installing"); j.done, j.total, j.current = int(m[1]), int(m[2]), m[4]; start = 0.5 if j.downloads else 0.05
        j.progress = start + (0.95 - start) * (j.done - 1 + (pct or 0) / 100) / max(1, j.total)
    elif m := TOTAL.match(line): j.phase, j.downloads = "Downloading", True; j.done, j.total = int(m[1]), int(m[2]); j.progress = 0.5 * (pct or 0) / 100
    elif CHECK.match(line): j.phase = "Checking"
    elif line.startswith(":: Retrieving packages"): j.phase, j.downloads = "Downloading", True
    elif line.startswith(":: Synchronizing"): j.phase = "Downloading"; j.current = "Package lists"
    elif line.startswith(":: Processing package"): j.phase = "Installing"
    elif line.startswith(":: Running post"): j.phase, j.current = "Finishing", ""
    elif j.phase == "Finishing" and (m := HOOK.match(line)): j.progress = 0.95 + 0.05 * int(m[1]) / int(m[2]); j.current = line[m.end():].strip(" .")[:60]
    elif j.phase == "Downloading" and pct is not None and (m := DOWN.match(line)):
        j.current = m[1]
        if not j.total: j.progress = 0.5 * pct / 100
    elif m := FLAT.search(line):
        j.phase = {"Uninstalling": "Removing"}.get(m[1], "Installing"); j.done, j.total = int(m[2] or 1), int(m[3] or 1); j.progress = (j.done - 1 + int(m[4]) / 100) / max(1, j.total)
    elif line.startswith("==> "):
        j.phase = "Building"; j.current = line[4:].strip(" .")[:80]

HINTS = [
    (r"error: 404|failed retrieving file|The requested URL returned error: 404", "The package lists on this computer are older than the server's. Run a full system update, then try again."),
    (r"exists in filesystem", "A file that no package owns is in the way. The log names it. Move that file aside and try again; do not force the install."),
    (r"unable to lock database|could not lock database", "Another package manager is running. Wait for it to finish. If none is running, see Health."),
    (r"signature .*(invalid|unknown trust|marginal)|corrupted package|key .*could not be", "A signature could not be verified. Update archlinux-keyring and cachyos-keyring with a full system update."),
    (r"not enough free disk space|No space left", "The disk is full. Free some space in Storage and try again."),
    (r"Could not resolve host|Temporary failure in name|Connection timed out|Failed to connect", "The server could not be reached. Check your internet connection."),
    (r"conflicting dependencies|are in conflict", "Two packages cannot be installed together. The log names them; remove one first if you no longer need it."),
    (r"breaks dependency|could not satisfy dependencies", "Something else still needs one of these packages. A full system update often solves this."),
    (r"One or more files did not pass the validity check", "A downloaded source does not match the recipe's checksum. The AUR maintainer usually has to fix this. Do not skip the check."),
    (r"unknown public key", "The recipe is signed with a key you do not have. Its AUR page normally says which key to import."),
]
def explain(text): return next((h for rx, h in HINTS if re.search(rx, text)), "")

def _spawn(j, s):
    argv = [str(a) for a in (s["argv"]() if callable(s["argv"]) else s["argv"])]
    if not argv: return 0
    full = [*PRIV, *argv] if s["root"] else argv
    j.phase, j.current = ("Authentication", "Waiting for your password") if s["root"] else ("Preparing", s["label"]); j.tell(True)
    with open(j.log, "a") as f: f.write(f"\n$ {' '.join(full)}\n")
    master, slave = pty.openpty(); fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 50, 132, 0, 0))
    def child(): os.setsid(); fcntl.ioctl(0, termios.TIOCSCTTY, 0)
    j.proc = subprocess.Popen(full, stdin=slave, stdout=slave, stderr=slave, preexec_fn=child, close_fds=True, cwd=s["cwd"], env={**C_ENV, "TERM": "xterm", **s["env"]})
    os.close(slave); j.fd = master; dec = codecs.getincrementaldecoder("utf-8")("replace"); buf = ""; out = open(j.log, "a"); text = []
    try:
        while True:
            try: data = os.read(master, 65536)
            except OSError: break
            if not data: break
            buf += dec.decode(data); parts = re.split(r"(\r\n|\n|\r|\x1b\[\d*[AF])", buf); buf = parts.pop()
            for line, end in zip(parts[::2], parts[1::2]):
                line = ANSI.sub("", line).replace("\x07", "").rstrip()
                if not line: continue
                _read(j, line); m = PCT.search(line)
                if m and int(m[1]) < 100 or text and text[-1] == line: continue  # progress bars: only the finished one
                out.write(line + "\n"); out.flush(); text.append(line); del text[:-400]; j.tail = text[-14:]
            j.tell()
        if buf.strip(): out.write(ANSI.sub("", buf) + "\n"); text.append(ANSI.sub("", buf).strip())
    finally: out.close(); os.close(master); j.fd = None
    code = j.proc.wait(); j.tail = text[-14:]; j.text = "\n".join(text); return code

def _wait_lock(j):
    """Never compete with another package manager: wait until its lock is gone."""
    while alpm.lock().exists():
        if j.stop: return
        j.phase, j.current = "Waiting", "Another package manager is running"; j.tell(True)
        with _cv: _cv.wait(2)

def _work(j):
    j.state, j.started = "running", time.time(); j.text = ""; j.log.touch(mode=0o600); emit("jobs", listing())
    try:
        for s in j.p["steps"]:
            if (s["root"] or s.get("locks")) and not s.get("nolock"): _wait_lock(j)
            if j.stop: raise InterruptedError
            if j.p["verify"] and s is j.p["steps"][0]: j.p["verify"]()
            code = _spawn(j, s)
            if j.stop and code: raise InterruptedError
            if s["root"] and code in (126, 127) and "error" not in j.text.lower().replace("error executing", ""):
                if code == 126: raise InterruptedError
                raise Problem("The administrator prompt could not be completed. " + j.text[-200:])
            if code not in s["ok"]:
                lines = j.text.split("\n"); errs = [m[1] for l in lines if (m := re.search(r"(error: .+|==> ERROR.+)$", l))] or [l for l in lines if re.match(r"(E:|Error)", l)]; detail = [l for l in lines if "exists in filesystem" in l]
                j.hint = explain(j.text); raise Problem((errs[-1] + (". " + "; ".join(detail[:3]) if detail else "") if errs else j.text.split("\n")[-1] or f"{s['label']} failed")[:400])
        if j.p["after"]: j.p["after"]()
        j.state, j.phase, j.progress = "done", "Finished", 1.0
    except InterruptedError: j.state, j.phase, j.error = "cancelled", "Cancelled", ""
    except Exception as e: j.state, j.phase, j.error = "failed", "Failed", str(e) or type(e).__name__
    j.finished, j.current = time.time(), ""; forget()
    try:
        from . import entries; entries.sync_all()
    except Exception as e: print("entries:", e)
    with open(RECORD, "a") as f: f.write(json.dumps({k: getattr(j, k) for k in ("id", "kind", "title", "state", "error", "hint", "names", "started", "finished")}) + "\n")
    tell(j); emit("jobs", listing()); emit("changed", j.kind)

def tell(j):
    n = settings()["notify"]
    if j.state == "done" and n["finished"] and j.finished - j.started > 3: notify(j.title.replace("Install ", "Installed ", 1).replace("Uninstall ", "Uninstalled ", 1).replace("Update ", "Updated ", 1), "Finished", "emblem-ok-symbolic")
    elif j.state == "failed" and n["failed"]: notify(j.title + " failed", j.error, "dialog-error", urgent=False)
    if j.state == "done" and n["restart"] and j.kind in ("upgrade", "install", "repair"):
        from .updates import restart
        if (r := restart()): notify("Restart to finish updating", r, "system-reboot")
def notify(title, body, icon="system-software-update", urgent=False):
    if which("notify-send"): run(["notify-send", "-a", "Applications", "-i", icon, *(["-u", "critical"] if urgent else []), "--", title, body])

history = []
def _loop():
    while True:
        with _cv:
            while not (j := next((x for x in queue if x.state == "queued"), None)): _cv.wait()
        _work(j)
        with _cv: queue.remove(j); history.insert(0, j); del history[8:]
        emit("jobs", listing())
threading.Thread(target=_loop, daemon=True).start()

closing = False
def approve(token, phrase=""):
    if closing: raise Problem("The backend is stopping. Try again in a moment.")
    p = plans.get(token)
    if not p: raise Problem("This review has expired. Open it again.")
    if p["public"]["phrase"] and phrase.strip() != p["public"]["phrase"]: raise Problem(f"Type “{p['public']['phrase']}” to confirm")
    del plans[token]; j = Job(p)
    with _cv: queue.append(j); _cv.notify_all()
    emit("jobs", listing()); return j.public()
def cancel(id):
    with _cv:
        j = next((x for x in queue if x.id == id), None)
        if not j: return
        if not j.can_cancel(): raise Problem("Files are being changed now. Stopping would leave the system half updated.")
        j.stop = True
        if j.state == "queued":
            queue.remove(j); j.state = "cancelled"; j.phase = "Cancelled"; history.insert(0, j)
        elif j.fd is not None:
            os.write(j.fd, b"\x03")  # the same as pressing Ctrl+C in a terminal; pacman cleans up after itself
            if j.phase == "Building":
                try: os.killpg(j.proc.pid, signal.SIGTERM)
                except OSError: pass
        _cv.notify_all()
    emit("jobs", listing())
def drain():
    """The service is stopping: drop what has not begun, let pacman finish what it is changing."""
    global closing; closing = True
    for j in list(queue):
        if j.can_cancel():
            try: cancel(j.id)
            except Problem: pass
def busy(): return bool(queue)
def listing(): return [j.public() for j in queue + history]
def record():
    out = []
    try:
        for l in open(RECORD): out.append(json.loads(l))
    except (FileNotFoundError, ValueError): pass
    return out[::-1]
def read_log(id):
    p = LOGS / f"{int(id)}.log"
    if not p.exists(): raise Problem("This log has been deleted")
    return p.read_text(errors="replace")[-400_000:]
def tidy():
    old = time.time() - settings()["logDays"] * 86400
    for p in LOGS.glob("*.log"):
        if p.stat().st_mtime < old: p.unlink()
