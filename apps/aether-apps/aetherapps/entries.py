"""Desktop entries: reading, validating and writing user-level versions of them.

A packaged file is never touched. What you change is stored in overrides.json as single fields and
merged over the packaged file, so an app update still brings its own changes to every other field."""
import os, re, shlex, tempfile
from pathlib import Path
from .common import CONFIG, DATA, DATA_HOME, USER_APPS, Problem, load, run, save, which, write

OVERRIDES = CONFIG / "overrides.json"
ORIGINALS = DATA / "originals"   # your own files, as they were before the first change
MARK = "X-Aether-Apps"             # "override" or "shortcut" or "appimage" in files written here
SYSTEM = [Path("/usr/local/share"), Path("/usr/share")]
FLATPAK = [DATA_HOME / "flatpak/exports/share", Path("/var/lib/flatpak/exports/share")]
LOCAL = re.compile(r"\[.*\]$")
ID = re.compile(r"^[A-Za-z0-9_@. +-]+$")

def check_id(i):
    if not isinstance(i, str) or not ID.match(i) or i.startswith("."): raise Problem(f"Not an application id: {i!r}")
    return i

class Entry:
    """A .desktop file that keeps its comments, order and other groups when written back."""
    def __init__(self, text=""):
        self.lines = text.replace("\r\n", "\n").rstrip("\n").split("\n") if text.strip() else ["[Desktop Entry]", "Type=Application"]
    def _span(self):
        start = next((i for i, l in enumerate(self.lines) if l.strip() == "[Desktop Entry]"), None)
        if start is None: raise Problem("The file has no [Desktop Entry] section")
        return start + 1, next((i for i in range(start + 1, len(self.lines)) if self.lines[i].startswith("[")), len(self.lines))
    def all(self):
        a, b = self._span(); out = {}
        for l in self.lines[a:b]:
            if "=" in l and not l.lstrip().startswith("#"): k, v = l.split("=", 1); out.setdefault(k.strip(), v.strip())
        return out
    def get(self, k, default=""): return self.all().get(k, default)
    def set(self, k, v):
        a, b = self._span(); v = None if v is None else str(v)
        if v is not None and ("\n" in v or "\r" in v): raise Problem(f"{k} must be a single line")
        same = lambda l: LOCAL.sub("", l.split("=", 1)[0].strip()) == k and not l.startswith("#")
        hits = [i for i in range(a, b) if same(self.lines[i])]
        at = hits[0] if hits else max([i + 1 for i in range(a, b) if self.lines[i].strip()] or [a])
        self.lines = [l for i, l in enumerate(self.lines) if i not in hits]  # translations of a changed field go too
        if v is not None: self.lines.insert(at, f"{k}={v}")
    def text(self): return "\n".join(self.lines) + "\n"
    def actions(self): return [m[1] for l in self.lines if (m := re.match(r"\[Desktop Action (.+)\]", l))]

def esc(s): return s.replace("\\", "\\\\").replace("\n", "\\n")
def unesc(s): return re.sub(r"\\(.)", lambda m: {"s": " ", "n": "\n", "t": "\t", "r": "", "\\": "\\"}.get(m[1], m[0]), s)
def quote(arg):
    """One argument of Exec, quoted as the desktop entry specification asks."""
    if arg and re.fullmatch(r"[A-Za-z0-9_@%+=:,./-]+", arg): return arg
    return '"' + re.sub(r'(["`$\\])', r"\\\1", arg) + '"'
def join(args): return esc(" ".join(map(quote, args)))
def split(exec_):
    try: return shlex.split(unesc(exec_))
    except ValueError as e: raise Problem(f"The command has an unclosed quote ({e})")

def roots(): return [(USER_APPS, "user"), *((p / "applications", "flatpak") for p in FLATPAK), *((p / "applications", "system") for p in SYSTEM)]
def scan():
    """Every entry: id -> [(path, kind), ...], most important first."""
    out = {}
    for root, kind in roots():
        if not root.is_dir(): continue
        for d, _, fs in os.walk(root, followlinks=True):
            for f in fs:
                if f.endswith(".desktop"):
                    p = Path(d) / f; out.setdefault(str(p.relative_to(root)).replace("/", "-")[:-8], []).append((p, kind))
    return out

def packaged(i, table=None):
    for p, kind in (table or scan()).get(i, []):
        if kind != "user": return p
    return None
def overrides(): return load(OVERRIDES, {})

def base(i, table=None):
    """The entry before any change made here, and whether it comes from a package."""
    if (ORIGINALS / f"{i}.desktop").exists(): return Entry((ORIGINALS / f"{i}.desktop").read_text()), False
    p = packaged(i, table)
    if p: return Entry(p.read_text(errors="replace")), True
    p = USER_APPS / f"{i}.desktop"
    if p.exists(): return Entry(p.read_text(errors="replace")), False
    raise Problem(f"There is no desktop entry called {i}")

def program(entry):
    """The program an entry starts, seen through env and wrappers."""
    args = split(entry.get("Exec"))
    while args and (args[0].rsplit("/", 1)[-1] == "env" or re.match(r"^\w+=", args[0])): args = args[1:]
    return args[0] if args else ""

def check(entry, i="app"):
    """(errors, warnings) for an entry, from the official validator plus our own look at the command."""
    errors, warnings = [], []
    with tempfile.TemporaryDirectory() as d:  # under its own name, which the validator looks at too
        tmp = Path(d) / f"{i}.desktop"; tmp.write_text(entry.text())
        for l in run(["desktop-file-validate", tmp])[1].splitlines():
            m = l.split(": ", 1)[-1]
            if m.startswith("error: "): errors.append(m[7:])
            elif m.startswith("warning: "): warnings.append(m[9:])
    e = entry.all()
    if not e.get("Name", "").strip(): errors.append("The name is empty")
    if e.get("Type", "Application") == "Application":
        try:
            p = program(entry)
            if not p and e.get("DBusActivatable") != "true": errors.append("There is no command to run")
            elif p and not (Path(p).is_file() if p.startswith("/") else which(p)): warnings.append(f"The program “{p}” was not found")
        except Problem as x: errors.append(str(x))
    if e.get("Path") and not Path(unesc(e["Path"])).is_dir(): warnings.append(f"The folder {e['Path']} does not exist")
    return errors, warnings

def compose(i, table=None):
    entry, pack = base(i, table); changes = overrides().get(i, {})
    for k, v in changes.items(): entry.set(k, v)
    if "Exec" in changes and entry.get("DBusActivatable") == "true": entry.set("DBusActivatable", "false")  # or the command would be ignored
    if "Exec" in changes and entry.get("TryExec"): entry.set("TryExec", None)
    entry.set(MARK, "override"); return entry

def refresh_mime(): run(["update-desktop-database", "-q", str(USER_APPS)])

def change(i, fields):
    """Set (or with None, reset) fields of an entry. Returns warnings."""
    check_id(i); table = scan(); original, pack = base(i, table); was = original.all(); o = overrides(); mine = dict(o.get(i, {}))
    path = USER_APPS / f"{i}.desktop"
    for k, v in fields.items():
        if not re.fullmatch(r"[A-Za-z0-9-]+", k) or k == MARK: raise Problem(f"Not a desktop entry field: {k}")
        if v is None or str(v) == was.get(k, ""): mine.pop(k, None)
        else: mine[k] = str(v)
    own = path.exists() and Entry(path.read_text(errors="replace")).get(MARK)
    if own in ("shortcut", "appimage") and not (ORIGINALS / f"{i}.desktop").exists():  # made here: edit it directly
        e = Entry(path.read_text())
        for k, v in fields.items(): e.set(k, v)
        errors, warnings = check(e)
        if errors: raise Problem("Not saved. " + "; ".join(errors))
        write(path, e.text()); refresh_mime(); return warnings
    if path.exists() and own != "override": write(ORIGINALS / f"{i}.desktop", path.read_text(errors="replace"))
    if mine: o[i] = mine
    else: o.pop(i, None)
    test = Entry(original.text())
    for k, v in mine.items(): test.set(k, v)
    errors, warnings = check(test, i)
    if errors and fields and any(v is not None for v in fields.values()):
        known = check(original, i)[0]  # do not blame you for what the package got wrong
        if [e for e in errors if e not in known]: raise Problem("Not saved. " + "; ".join(errors))
    save(OVERRIDES, o); sync_one(i, table); refresh_mime(); return warnings

def sync_one(i, table=None):
    """Make the user-level file match overrides.json."""
    path, orig = USER_APPS / f"{i}.desktop", ORIGINALS / f"{i}.desktop"; table = table or scan()
    if i not in overrides():
        if orig.exists(): write(path, orig.read_text()); orig.unlink()
        elif path.exists() and Entry(path.read_text(errors="replace")).get(MARK) == "override": path.unlink()
        return
    if not orig.exists() and not packaged(i, table):  # uninstalled: keep the choices for a reinstall, drop the file
        if path.exists() and Entry(path.read_text(errors="replace")).get(MARK) == "override": path.unlink()
        return
    text = compose(i, table).text()
    if not path.exists() or path.read_text(errors="replace") != text: write(path, text)

def sync_all():
    table = scan()
    for i in set(overrides()) | {p.stem for p in ORIGINALS.glob("*.desktop")}: sync_one(i, table)
    # files written here whose choice was removed, for example by restoring a backup
    for p in USER_APPS.glob("*.desktop"):
        if p.stem not in overrides() and Entry(p.read_text(errors="replace")).get(MARK) == "override": p.unlink()
    refresh_mime()

def restore(i): check_id(i); return change(i, {k: None for k in overrides().get(i, {})})

FIELDS = ["Name", "GenericName", "Comment", "Exec", "Icon", "Path", "Categories", "Keywords", "Terminal", "StartupNotify", "StartupWMClass", "MimeType", "NoDisplay", "Hidden"]
def read(i):
    check_id(i); table = scan(); original, pack = base(i, table); path = next((p for p, _ in table.get(i, [])), None)
    now = Entry(path.read_text(errors="replace")) if path else original
    errors, warnings = check(now, i)
    return {"id": i, "path": str(path or ""), "packaged": str(packaged(i, table) or ""), "made": now.get(MARK), "fields": {k: now.get(k) for k in FIELDS}, "original": {k: original.get(k) for k in FIELDS},
            "changed": list(overrides().get(i, {})), "errors": errors, "warnings": warnings, "text": now.text(), "actions": now.actions()}

def slug(s): return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")[:40] or "app"
def fresh(prefix, name):
    n, taken = 1, scan()
    while (i := f"{prefix}-{slug(name)}" + (f"-{n}" if n > 1 else "")) in taken: n += 1
    return i
