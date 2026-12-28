"""Shortcuts of applications, read only from what each one really publishes:
its configuration, its own shortcut list inside the program, or its installed manual.
Apps whose format for custom shortcuts is documented can be edited; the rest are shown and pointed to."""
import functools, glob, gzip, json, mmap, os, re, signal, struct, tomllib
from pathlib import Path
from . import keys, names
from .common import CACHE, HOME, Problem, load, run, short, which, write

OURS = "Written by Aether Keys. Change these shortcuts in its window; this file is replaced each time."


def cached(tag, sources, make):
    """Reading a program's files is slow; the result is kept until one of them changes."""
    stamp = [[str(p), os.stat(p).st_mtime_ns if os.path.exists(p) else 0] for p in [__file__, *sources]]
    f = CACHE / f"{tag}.json"
    old = load(f, {})
    if old.get("stamp") == stamp: return old["value"]
    value = make()
    write(f, json.dumps({"stamp": stamp, "value": value}))
    return value


def combos(text, sep=" "):
    out = [keys.parse(t) for t in text.split(sep)]
    return out if all(out) else None


def pretty(name):
    name = re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", name).replace("_", " ").replace("-", " ").strip()
    return (name[:1].upper() + name[1:].lower()) if name else name


class App:
    """base(): [{key: [chord, ...], action, name, group}] as the app has them without our changes.
    state: {slot: {"to": [chord] or None, "action", "name", "from"}}, kept in Aether Keys's state.json."""
    id = name = desktop = source = how = ""
    editable = False
    needs = ""
    def present(self): return bool(which(self.needs))
    def base(self, state): return []
    def write(self, state): raise Problem(f"{self.name} has no way to change shortcuts from outside")
    def files(self): return []
    def slot(self, row): return " ".join(row["key"]) + "|" + row["action"]
    def allowed(self, combo): return None


class Kitty(App):
    id, name, desktop, needs, editable = "kitty", "Kitty", "kitty", "kitty", True
    source = "Read by kitty itself from its defaults and your kitty.conf"
    how = "Saved to ~/.config/kitty/aether-keys.conf, which kitty.conf includes. Open terminals pick it up at once."
    dir = HOME / ".config/kitty"
    own = dir / "aether-keys.conf"
    READ = '''def main():
    import json, sys
    from kitty.config import load_config
    from kitty.key_encoding import functional_key_number_to_name_map as names
    def key(k):
        c = names.get(k.key) or (chr(k.key) if k.key else "")
        return "+".join([n for n, b in (("super", 8), ("ctrl", 4), ("alt", 2), ("shift", 1)) if k.mods & b] + [c.lower()])
    bad = []
    o = load_config(sys.argv[-1], accumulate_bad_lines=bad)
    last = {} # of several lines for the same keys, kitty follows the last
    for d in (x for m in o.keyboard_modes.values() if not m.name for l in m.keymap.values() for x in l):
        last[(key(d.trigger), *[key(k) for k in getattr(d, "rest", ())], d.options.when_focus_on)] = d.definition
    out = [[list(k[:-1]), v] for k, v in last.items() if v]
    print(json.dumps({"map": out, "bad": [str(b) for b in bad]}))
main()'''
    def read(self, conf):
        code, out, err = run("kitty", "+runpy", self.READ, conf, timeout=15)
        try: return json.loads(out.strip().splitlines()[-1])
        except (ValueError, IndexError): raise Problem("kitty could not read its configuration: " + (err.strip().splitlines() or ["no answer"])[-1])
    def files(self): return [self.dir / "kitty.conf", self.own]
    def base(self, state):
        rows = [r for r in cached("kitty", [*glob.glob(str(self.dir / "*.conf")), which("kitty")], lambda: self.read(self.dir / "kitty.conf"))["map"]]
        ours = {" ".join(s["to"]) for s in state.values() if s["to"]}
        out, have = [], set()
        for chords, act in rows:
            ks = [keys.parse(c) for c in chords]
            if not all(ks) or act in ("no_op", "discard_event") or " ".join(ks) in ours: continue
            out.append({"key": ks, "action": act, "name": pretty(act.split(" ", 1)[0]) + (": " + act.split(" ", 1)[1] if " " in act else ""), "group": ""})
            have.add(self.slot(out[-1]))
        return out + [{"key": s["from"], "action": s["action"], "name": s["name"], "group": ""} for k, s in state.items() if k not in have]
    def spell(self, chords):
        out = []
        for c in chords:
            mods, k = keys.split(c)
            sym = {"prior": "page_up", "next": "page_down", "return": "enter"}.get(k) or (keys.LABEL[k] if k in keys.LABEL and len(keys.LABEL[k]) == 1 and k not in ("left", "right", "up", "down", "minus") else k)
            out.append("+".join([*mods, {"plus": "plus", "+": "plus"}.get(sym, sym)]))
        return ">".join(out)
    def write(self, state):
        conf = self.dir / "kitty.conf"
        text = conf.read_text() if conf.exists() else ""
        lines = [f"# {OURS}"]
        for s in state.values(): lines.append(f"map {self.spell(s['from'])} no_op")
        for s in state.values():
            if s["to"]: lines.append(f"map {self.spell(s['to'])} {s['action']}")
        write(self.own, "\n".join(lines) + "\n")
        if state and not re.search(r"^include\s+aether-keys\.conf", text, re.M): write(conf, text.rstrip("\n") + "\n\ninclude aether-keys.conf\n")
        bad = self.read(conf)["bad"]
        if bad: raise Problem("kitty does not accept this: " + bad[0])
        for p in glob.glob("/proc/[0-9]*"): # only your own kitty windows, by the signal kitty has for this
            try:
                if Path(p, "comm").read_text().strip() == "kitty" and os.stat(p).st_uid == os.getuid() and f"HOME={HOME}".encode() in Path(p, "environ").read_bytes().split(b"\0"): os.kill(int(p[6:]), signal.SIGUSR1)
            except OSError: pass


class Code(App):
    id, name, desktop, needs, editable = "code", "VS Code", "code-oss", "code", True
    source = "Read from the installed program and your keybindings.json. Extensions are not included, and a few shortcuts whose code cannot be read for certain are left out."
    how = "Saved to VS Code's own keybindings.json, inside a marked block. VS Code picks it up at once. A shortcut you set here works everywhere in VS Code, not only in the part it was made for."
    file = HOME / ".config/Code - OSS/User/keybindings.json"
    bundle = "/usr/lib/code/out/vs/workbench/workbench.desktop.main.js"
    START, END = "// Aether Keys: start of its shortcuts", "// Aether Keys: end"
    def present(self): return os.path.exists(self.bundle)
    def files(self): return [self.file]
    CODES = {1: "backspace", 2: "tab", 3: "enter", 9: "escape", 10: "space", 11: "pageup", 12: "pagedown", 13: "end", 14: "home", 15: "left", 16: "up", 17: "right", 18: "down", 19: "insert", 20: "delete", 58: "menu", 85: "semicolon", 86: "equal", 87: "comma",
             88: "minus", 89: "period", 90: "slash", 91: "grave", 92: "bracketleft", 93: "backslash", 94: "bracketright", 95: "apostrophe", 108: "kp_multiply", 109: "kp_add", 111: "kp_subtract", 112: "kp_decimal", 113: "kp_divide",
             **{21 + i: str(i) for i in range(10)}, **{31 + i: chr(97 + i) for i in range(26)}, **{59 + i: f"f{i + 1}" for i in range(24)}}
    def number(self, n):
        out = []
        for part in (n & 0xffff, n >> 16):
            if not part: continue
            k = self.CODES.get(part & 0xff)
            if not k: return None
            c = keys.parse("+".join([m for m, b in (("ctrl", 2048), ("shift", 1024), ("alt", 512), ("super", 256)) if part & b] + [k]))
            if not c: return None
            out.append(c)
        return out or None
    def scan(self):
        js = Path(self.bundle).read_text(errors="replace")
        nls = load("/usr/lib/code/out/nls.messages.json", [])
        out, seen = [], set()
        def around(at):
            """Starts of the objects this position is in, innermost first."""
            depth, i, low = 0, at, max(0, at - 2500)
            while i > low:
                i -= 1
                if js[i] == "}": depth += 1
                elif js[i] == "{":
                    if depth: depth -= 1
                    else: yield i
        def word(name, at): # a constant: an ID in the class just before, or a variable set once
            if name.endswith(".ID"):
                near = re.findall(r'\bID="([\w.\-]+)"', js[max(0, at - 1500):at])
                return near[-1] if near else None
            return props.get(name.split(".")[1]) if "." in name else constants.get(name)
        constants = {}
        for m in re.finditer(r'(?<![\w$.])([\w$]+)="((?:workbench|editor|notebook|search|list|explorer|file|debug|breadcrumbs|notifications)\.[\w.\-]+|[a-z]\w+(?:\.\w+)*)"', js): constants[m[1]] = None if m[1] in constants else m[2]
        props = {}
        for m in re.finditer(r'(?<=[{,])([A-Z]\w{4,}):"([\w.\-]+)"', js): props[m[1]] = None if props.get(m[1], m[2]) != m[2] else m[2]
        numbers = {}
        for m in re.finditer(r'(?<![\w$.])([\w$]+)=\{[^{}]*?primary:(\d+)', js): numbers[m[1]] = None if m[1] in numbers else m[2]
        for m in re.finditer(r'(?<![\w$])primary:(?:(\d+)|([\w$]+)\.primary|[\w$]+\((\d+),(\d+)\))(?=[,}])', js):
            value = m[1] or numbers.get(m[2]) or m[3] and (int(m[4]) << 16) + int(m[3])
            ident, piece, foreign, after = None, "", False, js[m.end():m.end() + 400]
            for level, start in enumerate(around(m.start())):
                if level == 0 and re.search(r"(?:mac|win|linux):$", js[start - 6:start]): foreign = True; break
                if level > 3: break
                piece = js[start:m.start()]
                got = re.search(r'^\{(?:(?!\{).)*?\bid:(?:"([\w.\-]+)"|([\w$]+(?:\.\w+)?)(?=,))', piece) or level == 0 and re.match(r'(?:,(?:mac|win):\{[^{}]*\})*,id:(?:"([\w.\-]+)"|([\w$]+(?:\.\w+)?)(?=,))', after)
                if got: ident = got[1] or word(got[2], start); break
            if foreign or not value or not ident or ident.startswith("_"): continue
            title = re.search(r'(?:label|title):(?:\{(?:\.\.\.)?(?:value:)?)?[\w$]+\(\d+,"((?:[^"\\]|\\.)+)"\)', piece) or re.search(r'(?:label|title):[\w$]+\((\d+),null\)', piece)
            linux = re.match(r'(?:,(?!linux:)\w+:(?:\{(?:[^{}]|\{[^{}]*\})*\}|\[[^\]]*\]|[^,{}\[\]()]+))*,linux:\{(?:primary:(?:(\d+)|[\w$]+\((\d+),(\d+)\))(?=[,}]))?', after)
            if linux: value = linux[1] or linux[2] and (int(linux[3]) << 16) + int(linux[2])
            if not value: continue # differs on Linux in a way that cannot be read for certain
            ks = self.number(int(value))
            if not ks or (ident, tuple(ks)) in seen: continue
            seen.add((ident, tuple(ks)))
            name = title[1] if title else ""
            if name.isdigit(): name = nls[int(name)] if int(name) < len(nls) else ""
            name = re.sub(r"&&|\.\.\.$", "", name).replace("\\u2026", "") or pretty(ident.split(".")[-1])
            out.append({"key": ks, "action": ident, "name": name, "group": pretty(ident.split(".")[-2]) if ident.count(".") > 1 else ""})
        return out
    @staticmethod
    def jsonc(text):
        text = re.sub(r'("(?:[^"\\]|\\.)*")|//[^\n]*|/\*.*?\*/', lambda m: m[1] or "", text, flags=re.S)
        return json.loads(re.sub(r'("(?:[^"\\]|\\.)*")|,(?=\s*[\]}])', lambda m: m[1] or "", text) or "[]")
    def strip(self, text): return re.sub(r"\n?[ \t]*" + re.escape(self.START) + r".*?" + re.escape(self.END) + r"[^\n]*", "", text, flags=re.S)
    def base(self, state):
        rows = [dict(r) for r in cached("code", [self.bundle], self.scan)]
        try: mine = self.jsonc(self.strip(self.file.read_text())) if self.file.exists() else []
        except ValueError: raise Problem("Your VS Code keybindings.json has a mistake in it; it is left alone")
        for e in mine:
            ks, cmd = combos(e.get("key", "")), e.get("command", "")
            if not ks or not cmd: continue
            if cmd.startswith("-"): rows = [r for r in rows if not (r["action"] == cmd[1:] and r["key"] == ks)]
            else: rows.append({"key": ks, "action": cmd, "name": next((r["name"] for r in rows if r["action"] == cmd), pretty(cmd.split(".")[-1])), "group": "Your own"})
        return rows
    def spell(self, chords):
        f = {"return": "enter", "prior": "pageup", "next": "pagedown", "apostrophe": "'", "grave": "`", "kp_add": "numpad_add", "kp_subtract": "numpad_subtract", "kp_multiply": "numpad_multiply", "kp_divide": "numpad_divide"}
        out = []
        for c in chords:
            mods, k = keys.split(c)
            out.append("+".join([{"super": "meta"}.get(m, m) for m in mods] + [f.get(k) or (keys.LABEL[k].replace("−", "-") if k in keys.LABEL and len(keys.LABEL[k]) == 1 and k not in ("left", "right", "up", "down") else k)]))
        return " ".join(out)
    def write(self, state):
        text = self.file.read_text() if self.file.exists() else "// Shortcuts that differ from VS Code's own\n[\n]\n"
        body = self.strip(text)
        self.jsonc(body) # stops here if it has a mistake
        rows = []
        for s in state.values():
            rows.append({"key": self.spell(s["from"]), "command": "-" + s["action"]})
            if s["to"]: rows.append({"key": self.spell(s["to"]), "command": s["action"]})
        if rows:
            end = body.rstrip().rfind("]")
            head = body[:end].rstrip()
            plain = re.sub(r"//[^\n]*|/\*.*?\*/", "", head, flags=re.S).rstrip()
            if plain.endswith("}"): # a comma after the last entry, which may have a comment behind it
                at = head.rfind("}") + 1; head = head[:at] + "," + head[at:]
            body = head + f"\n    {self.START}\n" + ",\n".join("    " + json.dumps(r) for r in rows) + f"\n    {self.END}\n" + body[end:]
        if len(self.jsonc(body)) != len(self.jsonc(self.strip(text))) + len(rows): raise Problem("keybindings.json would not have stayed readable, so it was not changed")
        write(self.file, body)


class Micro(App):
    id, name, desktop, needs, editable = "micro", "Micro", "micro", "micro", True
    source = "Read from the manual inside the installed program and your bindings.json"
    how = "Saved to ~/.config/micro/bindings.json. Takes effect the next time Micro starts."
    file = HOME / ".config/micro/bindings.json"
    def files(self): return [self.file]
    def key(self, k):
        k = re.sub(r"^(Ctrl|Alt|Shift)(?=\w{2})", r"\1-", re.sub(r"^(Ctrl|Alt)(Shift|Alt)", r"\1-\2-", k))
        return keys.parse("+".join(p for p in re.split(r"-(?=.)", k) if p)) if "<" not in k and "Mouse" not in k else None
    def defaults(self):
        d = Path(which("micro")).read_bytes()
        i = d.find(b"# Default keybinding configuration")
        m = re.search(rb"```json\s*(\{.*?\n\})", d[i:i + 12000], re.S) if i > 0 else None
        return dict(re.findall(r'^\s*"([^"]+)":\s*"([^"]+)"', m[1].decode(), re.M)) if m else {}
    def base(self, state):
        rows = dict(cached("micro", [which("micro")], self.defaults))
        mine = load(self.file, {}) if self.file.exists() else {}
        ours = {self.spell(s["to"]) for s in state.values() if s["to"]} | {s["raw"] for s in state.values() if s.get("raw")}
        rows.update({k: v for k, v in mine.items() if k not in ours and isinstance(v, str)})
        out = []
        for k, v in rows.items():
            c = self.key(k)
            if c and v not in ("None", ""): out.append({"key": [c], "action": v, "raw": k, "name": pretty(re.split(r"[|,&]", v)[0].replace("command:", "").replace("command-edit:", "Command: ").strip()), "group": ""})
        return out
    def allowed(self, combo):
        if "super" in keys.split(combo)[0]: return "Programs in a terminal cannot see the Super key"
    def spell(self, chords):
        mods, k = keys.split(chords[0])
        big = {"return": "Enter", "prior": "PageUp", "next": "PageDown", "escape": "Esc", "backspace": "Backspace"}
        name = big.get(k) or (keys.LABEL[k].replace("−", "-") if k in keys.LABEL and len(keys.LABEL[k]) == 1 and k not in ("left", "right", "up", "down") else k if len(k) == 1 else k.capitalize())
        return "".join(m.capitalize() for m in mods) + name if len(name) > 1 else "-".join([m.capitalize() for m in mods] + [name])
    def write(self, state):
        try: mine = json.loads(self.file.read_text()) if self.file.exists() else {}
        except ValueError: raise Problem("Micro's bindings.json has a mistake in it; it is left alone")
        note = self.file.with_name("aether-keys.json")
        for k, old in load(note, {}).items(): # take out what we put in, back to what you had
            if old is None: mine.pop(k, None)
            else: mine[k] = old
        put = {}
        for s in state.values(): put[s["raw"]] = "None"
        for s in state.values():
            if s["to"]: put[self.spell(s["to"])] = s["action"]
        write(note, json.dumps({k: mine.get(k) for k in put}))
        mine.update(put)
        write(self.file, json.dumps(mine, indent=4, ensure_ascii=False) + "\n")


class Alacritty(App):
    id, name, desktop, needs, editable = "alacritty", "Alacritty", "Alacritty", "alacritty", True
    source = "Read from Alacritty's installed manual (alacritty-bindings) and your alacritty.toml"
    how = "Saved to ~/.config/alacritty/aether-keys.toml, which alacritty.toml imports. Open windows pick it up at once."
    dir = HOME / ".config/alacritty"
    own = dir / "aether-keys.toml"
    def files(self): return [self.dir / "alacritty.toml", self.own]
    def manual(self):
        out, text = [], run("man", "5", "alacritty-bindings", env={**os.environ, "MANWIDTH": "200", "LC_ALL": "C.UTF-8", "MAN_KEEP_FORMATTING": ""})[1]
        text, part = re.sub(r".\x08", "", re.sub(r"\x1b\[[0-9;]*m", "", text)), ""
        for line in text.splitlines():
            if line.strip() and "│" not in line and not re.search("[┌├└]", line): part = line.strip()
            cells = [c.strip().strip('"') for c in line.split("│")[1:-1]]
            if len(cells) != 4 or cells[0] in ("key", "") or re.search("mac|windows only", part, re.I): continue
            if cells[2] and re.search(r"(^|\|)(Vi|Search|Alt|AppCursor|AppKeypad)", cells[2]): part_name = "Vi mode" if "Vi" in cells[2] and "~Vi" not in cells[2] else "Search"
            else: part_name = ""
            if cells[3].startswith("chars"): continue
            c = keys.parse("+".join([*filter(None, cells[1].split("|")), cells[0]])) or keys.parse("+".join([*filter(None, cells[1].split("|")), "xf86" + cells[0]]))
            if c: out.append({"key": [c], "action": cells[3], "name": pretty(cells[3]), "group": part_name, "mode": cells[2], "raw": [cells[0], cells[1]]})
        return out
    def base(self, state):
        page = (glob.glob("/usr/share/man/man5/alacritty-bindings*") or [which("alacritty")])[0]
        rows = [dict(r) for r in cached("alacritty", [page], self.manual)]
        try: mine = tomllib.loads((self.dir / "alacritty.toml").read_text())
        except (OSError, ValueError): mine = {}
        for b in mine.get("keyboard", {}).get("bindings", []):
            c = keys.parse("+".join([*filter(None, b.get("mods", "").split("|")), b.get("key", "")]))
            if c and "action" in b:
                rows = [r for r in rows if r["key"] != [c] or r["mode"] != b.get("mode", "")]
                rows.append({"key": [c], "action": b["action"], "name": pretty(b["action"]), "group": "Your own", "mode": b.get("mode", ""), "raw": [b["key"], b.get("mods", "")]})
        return rows
    def entry(self, raw, mode, action):
        return "[[keyboard.bindings]]\n" + "".join(f"{k} = {json.dumps(v)}\n" for k, v in (("key", raw[0]), ("mods", raw[1]), ("mode", mode), ("action", action)) if v)
    def write(self, state):
        lines = [f"# {OURS}\n"]
        for s in state.values(): lines.append(self.entry(s["raw"], s["mode"], "ReceiveChar"))
        for s in state.values():
            if not s["to"]: continue
            mods, k = keys.split(s["to"][0])
            name = {"return": "Enter", "prior": "PageUp", "next": "PageDown", "left": "ArrowLeft", "right": "ArrowRight", "up": "ArrowUp", "down": "ArrowDown"}.get(k) or (keys.LABEL[k].replace("−", "-") if k in keys.LABEL and len(keys.LABEL[k]) == 1 else k.upper() if len(k) == 1 or re.fullmatch(r"f\d+", k) else k.capitalize())
            lines.append(self.entry([name, "|".join({"ctrl": "Control"}.get(m, m.capitalize()) for m in mods)], s["mode"], s["action"]))
        conf = self.dir / "alacritty.toml"
        text = conf.read_text() if conf.exists() else ""
        new = text
        if state and "aether-keys.toml" not in text:
            add = '"~/.config/alacritty/aether-keys.toml"'
            if re.search(r"^import\s*=\s*\[", text, re.M): new = re.sub(r"^(import\s*=\s*\[)\s*", lambda m: m[1] + add + ", ", text, count=1, flags=re.M)
            elif re.search(r"^\[general\]", text, re.M): new = re.sub(r"^\[general\].*$", lambda m: m[0] + f"\nimport = [{add}]", text, count=1, flags=re.M)
            else: new = f"[general]\nimport = [{add}]\n\n" + text
        try: tomllib.loads("\n".join(lines)); ok = not state or any("aether-keys.toml" in i for i in tomllib.loads(new)["general"]["import"])
        except (ValueError, KeyError): ok = False
        if not ok: raise Problem("alacritty.toml would not have stayed readable, so it was not changed")
        write(self.own, "\n".join(lines))
        if new != text: write(conf, new)


class Brave(App):
    id, name, desktop, needs = "brave", "Brave", "brave-browser", "brave"
    source = "Read from your Brave profile"
    how = "Brave keeps these to itself and would overwrite a change from outside. Change them in Brave, at brave://settings/system/shortcuts"
    link = "brave://settings/system/shortcuts"
    file = HOME / ".config/BraveSoftware/Brave-Browser/Default/Preferences"
    NAMES = {33000: "Back", 33001: "Forward", 33002: "Reload", 33003: "Home page", 33007: "Reload without the cache", 34000: "New window", 34001: "New private window", 34012: "Close the window", 34014: "New tab", 34015: "Close the tab", 34016: "Next tab", 34017: "Previous tab",
             **{34018 + i: f"Go to tab {i + 1}" for i in range(8)}, 34026: "Go to the last tab", 34028: "Reopen the closed tab", 34030: "Fullscreen", 34032: "Move the tab right", 34033: "Move the tab left", 34062: "Next tab", 34063: "Previous tab", 35000: "Bookmark this page", 35001: "Bookmark all tabs",
             35002: "View page source", 35003: "Print", 35004: "Save the page", 35007: "Print with the system dialog", 37000: "Find in the page", 37001: "Find the next match", 37002: "Find the previous match", 37003: "Stop finding", 38001: "Zoom in", 38002: "Normal zoom", 38003: "Zoom out",
             39000: "Focus the toolbar", 39001: "Focus the address bar", 39002: "Search from the address bar", 39003: "Focus the menu", 39004: "Focus the next pane", 39005: "Focus the previous pane", 39006: "Focus the bookmarks bar", 40000: "Open a file", 40004: "Developer tools",
             40005: "JavaScript console", 40009: "Show or hide the bookmarks bar", 40010: "History", 40011: "Bookmark manager", 40012: "Downloads", 40013: "Clear browsing data", 40019: "Help", 40021: "Open the menu", 40023: "Inspect an element", 40134: "Profiles", 40237: "Developer tools",
             40260: "Caret browsing", 40286: "Task manager", 52500: "Search tabs", 56003: "New private window with Tor", 56041: "Mute the tab"}
    def present(self): return self.file.exists()
    def base(self, state):
        out = []
        for num, ks in load(self.file, {}).get("brave", {}).get("accelerators", {}).items():
            for k in ks:
                c = keys.parse(re.sub(r"\+(Key|Digit)(?=.$)", "+", re.sub(r"^(Key|Digit)(?=.$)", "", re.sub(r"Numpad(?=\d$)", "kp_", k.replace("NumpadAdd", "kp_add").replace("NumpadSubtract", "kp_subtract").replace("AltGr+", "?")))).replace("Browser", "xf86"))
                known = self.NAMES.get(int(num))
                if c: out.append({"key": [c], "action": num, "name": known or f"Brave command {num}", "note": "" if known else "Brave does not publish what this number stands for; its settings page shows the name", "group": ""})
        return out


class Manual(App):
    """KDE applications: from the installed handbook."""
    def __init__(self, desktop, name, book):
        self.id = self.desktop = desktop; self.name, self.book = name, book
        self.source = "Read from its installed handbook, so these are the defaults"
        self.how = f"Change them in {name}: menu, Configure, Configure Keyboard Shortcuts"
    def present(self): return True
    def scan(self):
        out, text = [], Path(self.book).read_text(errors="replace")
        for m in re.finditer(r"<shortcut>(.*?)</shortcut>(.*?)</menuchoice>.*?(?:<para>(.*?)</para>|</varlistentry>)", text, re.S):
            items = re.findall(r"<gui(?:menu|submenu|menuitem)>(.*?)</gui", m[2], re.S)
            for combo in re.findall(r"<keycombo.*?</keycombo>|<keycap>[^<]*</keycap>(?![^<]*</keycombo>)", m[1], re.S):
                parts = re.findall(r"&(\w+);|<keycap>(.*?)</keycap>", combo)
                c = keys.parse("+".join(a or b.strip("&;") for a, b in parts))
                if c and items: out.append({"key": [c], "action": "/".join(items), "name": re.sub(r"&\w+;", "", items[-1]).strip(), "group": items[0] if len(items) > 1 else "", "note": re.sub(r"\s+", " ", re.sub(r"<[^>]+>|&(?=\w+;)|;", "", m[3] or "")).strip()[:160]})
        return [r for i, r in enumerate(out) if (r["key"], r["name"]) not in [(x["key"], x["name"]) for x in out[:i]]]
    def base(self, state): return cached("kde-" + self.id, [self.book], self.scan)


class Gtk(App):
    """GNOME-style applications: from the shortcut window built into the program."""
    def __init__(self, desktop, name, where, rows):
        self.id = self.desktop = desktop; self.name, self.where, self.rows = name, where, rows
        self.source = "Read from the shortcut list inside the program"
        self.how = f"{name} has no setting for its shortcuts, so they can only be looked at. In the app, Ctrl+? opens the same list."
    def present(self): return True
    def base(self, state): return self.rows


def resources(path):
    """Resource bundles inside a program or a .gresource file."""
    with open(path, "rb") as fh, mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ) as f:
        if f[:8] == b"GVariant": yield f[:]; return
        if f[:5] != b"\x7fELF\x02": return
        off, = struct.unpack_from("<Q", f, 0x28); size, n, names_at = struct.unpack_from("<HHH", f, 0x3A)
        if not off or not n: return
        heads = [struct.unpack_from("<IIQQQQIIQQ", f, off + i * size) for i in range(n)]
        table = f[heads[names_at][4]:heads[names_at][4] + heads[names_at][5]]
        for h in heads:
            if table[h[0]:table.index(b"\0", h[0])].startswith(b".gresource"): yield f[h[4]:h[4] + h[5]]


def gtk_rows(path):
    from gi.repository import Gio, GLib
    import xml.etree.ElementTree as ET
    def walk(r, at="/"):
        for c in r.enumerate_children(at, 0): yield from walk(r, at + c) if c.endswith("/") else [at + c]
    out = []
    for blob in resources(path):
        try: r = Gio.Resource.new_from_data(GLib.Bytes.new(blob)); all_ = [p for p in walk(r) if re.search(r"(shortcut|help-overlay)[^/]*\.ui$", p)]
        except GLib.Error: continue
        for p in all_:
            try: root = ET.fromstring(r.lookup_data(p, 0).get_data())
            except (ET.ParseError, GLib.Error): continue
            def visit(node, group):
                props = {q.get("name"): (q.text or "") for q in node.findall("property")}
                kind = node.get("class", "")
                if re.search("Shortcuts(Group|Section)$", kind): group = props.get("title") or group
                if re.search("Shortcuts?(Item|Shortcut)$", kind):
                    for a in props.get("accelerator", "").split():
                        c = keys.parse("+".join(re.findall(r"<(\w+)>", a) + [re.sub(r"<\w+>", "", a)]))
                        if c: out.append({"key": [c], "action": props.get("action-name", ""), "name": props.get("title", "").rstrip("."), "group": group})
                for ch in node: visit(ch, group)
            visit(root, "")
    return out


def found():
    """All applications Aether Keys can say something about, and the installed ones it cannot."""
    entries, apps, used = names.desktop_entries(), [], set()
    for a in (Kitty(), Code(), Brave(), Alacritty(), Micro()):
        if a.present(): apps.append(a); used.add(a.desktop)
    others, had = [], {names.program(entries[u]["exec"])[0] for u in used if u in entries}
    for e in sorted((e for e in entries.values() if not e["hidden"] and e["id"] not in used and e["exec"]), key=lambda e: (e["id"].endswith("-kde"), e["id"])):
        prog = names.program(e["exec"])[0]
        if prog and prog not in had and (os.path.basename(prog) in ("sh", "bash", "env", "python3") or not had.add(prog)): others.append(e)
    def scan():
        out = {}
        for e in others:
            prog = names.program(e["exec"])[0]; path = which(prog) or ""; base = os.path.basename(prog)
            book = f"/usr/share/doc/HTML/en/{base}/index.docbook"
            if os.path.exists(book): out[e["id"]] = {"book": book}; continue
            if not path: continue
            rows = []
            for f in [os.path.realpath(path), *glob.glob(f"/usr/share/{base}/*.gresource"), *glob.glob(f"/usr/share/{e['id']}/*.gresource")]:
                try: rows += gtk_rows(f)
                except (OSError, ValueError, struct.error, ImportError): pass
            if rows: out[e["id"]] = {"rows": rows, "where": path}
        return out
    extra = cached("found", sorted({which(names.program(e["exec"])[0]) or e["path"] for e in others}), scan)
    silent = []
    for e in others:
        x = extra.get(e["id"])
        if x and "book" in x:
            a = Manual(e["id"], e["name"], x["book"])
            if a.base({}): apps.append(a); continue
        elif x: apps.append(Gtk(e["id"], e["name"], x["where"], x["rows"])); continue
        silent.append({"id": e["id"], "name": e["name"], "icon": e["icon"]})
    return apps, sorted(silent, key=lambda s: s["name"].lower())
