"""What a shortcut of yours can do. Each choice becomes one entry for config/aether-keys.lua: a command,
one of Hyprland's own actions, or a function of this desktop. Nothing here is free-form code."""
import os, re, shlex
from . import names
from .common import HOME, Problem, run, which

BIN = "$HOME/.local/bin/"
N = lambda k, label, lo, hi, d: {"key": k, "label": label, "type": "number", "min": lo, "max": hi, "default": d}
P = lambda k, label, options, d=None: {"key": k, "label": label, "type": "pick", "options": options, "default": d or options[0][0]}
B = lambda k, label, d=False: {"key": k, "label": label, "type": "switch", "default": d}
T = lambda k, label, hint="": {"key": k, "label": label, "type": "text", "hint": hint, "default": ""}
DIRS = [["left", "Left"], ["right", "Right"], ["up", "Up"], ["down", "Down"]]
WS = [["1", "1"], ["2", "2"], ["3", "3"], ["4", "4"], ["5", "5"], ["6", "6"], ["7", "7"], ["8", "8"], ["9", "9"]]
START = [B("terminal", "Run in a terminal"), P("workspace", "Open on", [["", "Current workspace"]] + [[a, "Workspace " + b] for a, b in WS]), B("float", "Open as a floating window")]

KINDS = [  # id, group, label, icon, category, choices
    ["app", "Open", "Application", "apps", "Applications", [{"key": "id", "label": "Application", "type": "app", "default": ""}, *START[1:]]],
    ["command", "Open", "Command", "terminal", "Custom", [T("cmd", "Command", "for example: brave --new-window https://archlinux.org"), *START]],
    ["script", "Open", "Script", "description", "Custom", [{"key": "path", "label": "Script file", "type": "file", "default": ""}, T("args", "Arguments", "optional"), *START]],
    ["panel", "Desktop", "Open part of the desktop", "dashboard", "Applications", [P("what", "Open", [["launcher", "Application launcher"], ["center", "Control centre and notifications"], ["apps", "Application manager"], ["wallpaper", "Wallpaper manager"], ["clipboard", "Clipboard history"],
        ["emoji", "Emoji"], ["session", "Power menu"], ["keys", "Shortcut list"], ["aether-keys", "Aether Keys"], ["quick", "Aether Keys, quick view"]])]],
    ["wallpaper", "Desktop", "Change the wallpaper", "wallpaper", "Display", [P("what", "Do", [["next", "Next"], ["prev", "Previous"], ["random", "Random"], ["slideshow", "Slideshow on or off"], ["live", "Live wallpaper on or off"]])]],
    ["workspace", "Workspaces", "Go to a workspace", "view_carousel", "Workspaces", [P("to", "Workspace", WS + [["m+1", "Next"], ["m-1", "Previous"], ["emptym", "Next empty"], ["previous", "Last used"], ["special", "Scratchpad"]])]],
    ["sendto", "Workspaces", "Send the window to a workspace", "move_item", "Workspaces", [P("to", "Workspace", WS + [["m+1", "Next"], ["m-1", "Previous"], ["special", "Scratchpad"]]), B("follow", "Go there too")]],
    ["move", "Windows", "Move the window", "open_with", "Window Management", [P("dir", "Direction", DIRS)]],
    ["snap", "Windows", "Snap the window", "splitscreen_left", "Window Management", [P("dir", "Side", DIRS)]],
    ["resize", "Windows", "Resize the window", "aspect_ratio", "Window Management", [P("dir", "Edge moves", DIRS, "right"), N("px", "By pixels", 5, 800, 60)]],
    ["focus", "Windows", "Focus the window beside", "select_window", "Navigation", [P("dir", "Direction", DIRS)]],
    ["window", "Windows", "Change the window", "web_asset", "Window Management", [P("what", "Do", [["float", "Float or tile"], ["fullscreen", "Fullscreen"], ["maximise", "Maximise"], ["immersive", "Immersive mode"], ["minimise", "Minimise"], ["close", "Close"], ["center", "Centre"], ["pin", "Keep on all workspaces"], ["next", "Go to the next window"],
        ["desktop", "Show the desktop, and back"], ["snapmenu", "Choose a layout"], ["snapundo", "Undo the last layout"], ["tile", "Tile all windows"], ["free", "Free all windows"]])]],
    ["audio", "Sound and screen", "Sound", "volume_up", "Audio", [P("what", "Do", [["volume-up", "Volume up"], ["volume-down", "Volume down"], ["volume-mute", "Mute the sound"], ["mic-mute", "Mute the microphone"], ["output", "Next sound output"], ["play", "Play or pause"], ["next", "Next track"], ["previous", "Previous track"]])]],
    ["screen", "Sound and screen", "Screen", "brightness_6", "Display", [P("what", "Do", [["brightness-up", "Brighter"], ["brightness-down", "Dimmer"], ["off", "Turn the screen off"], ["zoom-in", "Zoom in"], ["zoom-out", "Zoom out"]])]],
    ["shot", "Sound and screen", "Screenshot", "screenshot_region", "Screenshots", [P("what", "Capture", [["shot-region", "Part of the screen"], ["shot-full", "The whole screen"], ["colour", "A colour"]])]],
    ["power", "Sound and screen", "Lock and power", "power_settings_new", "System", [P("what", "Do", [["lock", "Lock"], ["suspend", "Suspend"], ["logout", "Log out"], ["reboot", "Restart"], ["poweroff", "Shut down"]])]],
]
BY = {k[0]: k for k in KINDS}
REPEAT = {"volume-up", "volume-down", "brightness-up", "brightness-down", "zoom-in", "zoom-out"}


def catalog():
    return {"kinds": [dict(zip(("id", "group", "label", "icon", "cat", "params"), k)) for k in KINDS], "cats": names.CATS,
            "apps": sorted(({"id": e["id"], "name": e["name"], "icon": e["icon"]} for e in names.desktop_entries().values() if not e["hidden"]), key=lambda e: e["name"].lower())}


def clean(kind, given):
    if kind not in BY: raise Problem("Choose what the shortcut should do")
    out = {}
    for p in BY[kind][5]:
        v = (given or {}).get(p["key"], p["default"])
        if p["type"] == "number":
            try: v = max(p["min"], min(p["max"], int(v)))
            except (TypeError, ValueError): v = p["default"]
        elif p["type"] == "switch": v = bool(v)
        elif p["type"] == "pick":
            if v not in [o[0] for o in p["options"]]: raise Problem(f"{p['label']}: choose one of the options")
        else: v = str(v).replace("\0", "").strip()
        out[p["key"]] = v
    return out


def started(cmd, p, launch=True):
    """Launch options. A place to open on, or floating, is a Hyprland rule for this one start."""
    if p.get("terminal"): cmd = "kitty -e sh -c " + shlex.quote(cmd + '; printf "\\n[Enter closes this window] "; read -r _')
    if launch and which("uwsm") and (p.get("terminal") or p.get("float") or p.get("workspace")): cmd = "uwsm app -- " + cmd if re.match(r"^[\w./~-]+(\s|$)", cmd) and not re.search(r"[;&|<>]", re.sub(r"'[^']*'", "", cmd)) else cmd
    a = {"kind": "exec", "cmd": cmd}
    rules = {}
    if p.get("workspace"): rules["workspace"] = p["workspace"]
    if p.get("float"): rules["float"] = True
    if rules: a["rules"] = rules
    return a


def build(kind, given):
    """(act for the Lua side, name, category, words)"""
    p = clean(kind, given); cat, what = BY[kind][4], p.get("what", "")
    dsp = lambda name, *arg: {"kind": "dsp", "name": name, **({"arg": arg[0]} if arg else {})}
    ex = lambda cmd: {"kind": "exec", "cmd": cmd}
    if kind == "app":
        e = names.desktop_entries().get(p["id"])
        if not e: raise Problem("Choose an application")
        rest = {k: v for k, v in p.items() if k != "id"}
        if which("uwsm"): return {**started("uwsm app -- " + shlex.quote(e["id"] + ".desktop"), rest, False)}, "Open " + e["name"], cat, ""
        return started(e["exec"], {**rest, "terminal": e["terminal"]}), "Open " + e["name"], cat, ""
    if kind == "command":
        if not p["cmd"]: raise Problem("Enter a command")
        n = names.command(p["cmd"]); return started(p["cmd"], p), n[0], n[1], n[2]
    if kind == "script":
        path = os.path.expanduser(p["path"])
        if not os.path.isfile(path): raise Problem("That script file does not exist")
        call = shlex.quote(path) if os.access(path, os.X_OK) else interpreter(path) + " " + shlex.quote(path)
        return started(f"{call} {p['args']}".strip(), p), "Run " + os.path.basename(path), cat, "script"
    if kind == "panel":
        if what in ("aether-keys", "quick"): return ex(BIN + "aether-keys " + ("toggle" if what == "aether-keys" else "quick")), *names.command("aether-keys " + what)[:3]
        return ex(BIN + "aether-shell do " + what), *names.SHELL[what]
    if kind == "wallpaper": return ex(BIN + "aether-wall " + what), names.WALL[what], cat, "background"
    if kind == "workspace":
        if p["to"] == "special": return dsp("workspace.toggle_special"), *names.action("workspace.toggle_special", [])
        w = int(p["to"]) if p["to"].isdigit() else p["to"]; return dsp("focus", {"workspace": w}), *names.action("focus", [{"workspace": w}])
    if kind == "sendto":
        a = {"workspace": int(p["to"]) if p["to"].isdigit() else p["to"], "follow": p["follow"]}; return dsp("window.move", a), *names.action("window.move", [a])
    if kind == "move": a = {"direction": p["dir"][0]}; return dsp("window.move", a), *names.action("window.move", [a])
    if kind == "focus": a = {"direction": p["dir"]}; return dsp("focus", a), *names.action("focus", [a])
    if kind == "snap": return {"kind": "snap", "dir": p["dir"][0]}, f"Snap the window {p['dir']}", cat, "half side"
    if kind == "resize":
        x, y = {"left": (-1, 0), "right": (1, 0), "up": (0, -1), "down": (0, 1)}[p["dir"]]; a = {"x": x * p["px"], "y": y * p["px"], "relative": True}; return dsp("window.resize", a), *names.action("window.resize", [a])
    if kind == "window":
        own = {"immersive": ("Immersive mode on or off", "full screen"), "minimise": ("Minimise the window", "hide"), "desktop": ("Show the desktop, and back", "minimise all"), "snapmenu": ("Choose a window layout", "snap"), "snapundo": ("Undo the last window layout", "snap"), "tile": ("Tile all windows, or free them", "arrange"), "free": ("Free all windows", "float unsnap")}
        if what in own: return {"kind": what}, own[what][0], cat, own[what][1]
        d = {"float": ("window.float", {"action": "toggle"}), "fullscreen": ("window.fullscreen",), "maximise": ("window.fullscreen", {"mode": 1}), "close": ("window.close",), "center": ("window.center",), "pin": ("window.pin",), "next": ("window.cycle_next",)}[what]
        return dsp(*d), *names.action(d[0], list(d[1:]))
    if kind == "audio":
        if what == "output": return ex(BIN + "aether-keys sound-output"), "Switch to the next sound output", cat, "speakers headphones"
        return ex(BIN + "aether-shell do " + what), *names.SHELL[what]
    if kind == "screen":
        if what == "off": return ex("sleep 0.6; hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'"), "Turn the screen off", cat, "monitor sleep"
        if what.startswith("zoom"): return {"kind": "zoom", "by": 0.3 if what == "zoom-in" else -0.3}, "Zoom in" if what == "zoom-in" else "Zoom out", cat, "magnifier"
        return ex(BIN + "aether-shell do " + what), *names.SHELL[what]
    if kind == "shot":
        if what == "colour": return ex("hyprpicker -a -n"), "Pick a colour from the screen", cat, "color"
        return ex(BIN + "aether-shell do " + what), *names.SHELL[what]
    if what == "lock": return ex(BIN + "aether-shell do lock"), *names.SHELL["lock"]
    cmd = {"suspend": "systemctl suspend", "logout": "uwsm stop" if which("uwsm") else "hyprctl dispatch 'hl.dsp.exit()'", "reboot": "systemctl reboot", "poweroff": "systemctl poweroff"}[what]
    return ex(cmd), {"suspend": "Suspend", "logout": "Log out", "reboot": "Restart the computer", "poweroff": "Shut down"}[what], cat, "power sleep"


def interpreter(path):
    with open(path, "rb") as f: head = f.readline(200)
    if head.startswith(b"#!"): return shlex.join(shlex.split(head[2:].decode(errors="replace")))
    return {".py": "python3", ".lua": "lua", ".fish": "fish", ".js": "node"}.get(os.path.splitext(path)[1], "sh")


RISK = [(r"\brm\s+(-\w*\s+)*-\w*[rf]", "It deletes files without asking"), (r"\b(mkfs|wipefs|dd)\b", "It can overwrite a disk"), (r"(curl|wget)[^|;]*\|\s*(sudo\s+)?(ba|z|fi)?sh", "It runs something downloaded from the internet"), (r"\bsudo\b|\bpkexec\b|\bdoas\b", "It asks for administrator rights"),
        (r"\b(shutdown|poweroff|reboot|halt)\b|systemctl\s+(poweroff|reboot|suspend)", "It turns the computer off or restarts it"), (r">\s*/dev/sd|>\s*/dev/nvme", "It writes straight to a disk"), (r"\bpacman\s+-\w*[RSU]|\b(paru|yay)\b", "It changes installed packages")]


def inspect(cmd, terminal=False):
    """Checks a command without running it."""
    out = {"errors": [], "warnings": [], "program": "", "path": ""}
    if not cmd.strip(): out["errors"].append("Enter a command"); return out
    code, _, err = run("sh", "-n", "-c", cmd, timeout=3)
    if code: out["errors"].append("The shell cannot read this: " + (re.sub(r"^.*?line \d+: ", "", err.strip().splitlines()[0]) if err.strip() else "syntax error")); return out
    prog, _ = names.program(re.split(r"\s*(?:&&|\|\||[;|&])\s*", cmd.strip())[0])
    out["program"] = prog
    if prog and prog not in ("cd", "if", "for", "while", "test", "[", "echo", "sleep", "exec", "eval", "read", "printf", "true", "false", ".", "set", "export", "(", "{") and "$" not in prog.replace("$HOME", ""):
        path = which(prog) or ("" if not prog.endswith(".desktop") else (names.desktop_entries().get(prog[:-8]) or {}).get("path", ""))
        out["path"] = path or ""
        if not path: out["errors"].append(f"{prog} is not installed" if "/" not in prog else f"{prog} does not exist or cannot be run")
    for pattern, text in RISK:
        if re.search(pattern, cmd): out["warnings"].append(text)
    if re.search(r"\bsudo\b", cmd) and not terminal: out["warnings"].append("sudo needs a terminal to ask for your password; switch on Run in a terminal")
    return out
