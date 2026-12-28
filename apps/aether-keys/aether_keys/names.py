"""What a Hyprland shortcut does, in words, from how it is written in the configuration."""
import configparser, functools, linecache, os, re, shlex
from pathlib import Path
from .common import HOME, run, short, which

CATS = ["System", "Window Management", "Workspaces", "Applications", "Dock", "Status Bar", "Media Controls", "Audio", "Display", "Screenshots", "Clipboard", "Navigation", "File Management", "Development", "Custom"]
SHELL = {  # aether-shell do ...
    "launcher": ("Open the application launcher", "Applications", "start menu run search programs"), "emoji": ("Choose an emoji", "Applications", "smiley symbol"), "overview": ("Overview of all windows and workspaces", "Window Management", "task view mission control"), "switcher": ("Switch between windows", "Window Management", "overview task alt-tab"),
    "center": ("Open notifications", "Status Bar", "notification centre center history"), "control": ("Open the Control Center", "Status Bar", "quick settings wifi bluetooth volume brightness night light vpn"), "shot-window": ("Screenshot the window in use", "Screenshots", "aether-capture"), "clipboard": ("Open clipboard history", "Clipboard", "paste copied"),
    "session": ("Open the power menu", "System", "shutdown reboot restart logout log out suspend sleep"), "keys": ("Show the shortcut list", "System", "help cheat sheet"), "lock": ("Lock the screen", "System", "password"),
    "wallpaper": ("Open the wallpaper manager", "Display", "background"), "apps": ("Open the application manager", "Applications", "install uninstall software"), "shot-region": ("Screenshot part of the screen", "Screenshots", "aether-capture area selection snip"),
    "shot-full": ("Screenshot the whole screen", "Screenshots", "aether-capture"), "volume-up": ("Turn the volume up", "Audio", "louder sound"), "volume-down": ("Turn the volume down", "Audio", "quieter sound"),
    "volume-mute": ("Mute or unmute the sound", "Audio", ""), "mic-mute": ("Mute or unmute the microphone", "Audio", ""), "play": ("Play or pause", "Media Controls", "music video"), "next": ("Next track", "Media Controls", "music song"),
    "previous": ("Previous track", "Media Controls", "music song"), "brightness-up": ("Make the screen brighter", "Display", "brightness up"), "brightness-down": ("Make the screen dimmer", "Display", "brightness down")}
WALL = {"next": "Next wallpaper", "prev": "Previous wallpaper", "random": "Random wallpaper", "live": "Turn the live wallpaper on or off", "slideshow": "Turn the wallpaper slideshow on or off", "open": "Open the wallpaper manager"}
WAY = {"l": "left", "r": "right", "u": "up", "d": "down", "left": "left", "right": "right", "up": "up", "down": "down"}
CODE = [  # (pattern in the config line, name, category, words for the search)
    (r"AetherTasks\.step\(1\)", "Switch to another window", "Window Management", "alt-tab switcher next cycle"), (r"AetherTasks\.step\(-1\)", "Switch windows, backwards", "Window Management", "alt-tab switcher previous cycle"),
    (r"AetherTasks\.overview", "Overview of all windows and workspaces", "Window Management", "task view mission control switcher expose"),
    (r"AetherSnap\.menu", "Choose a window layout", "Window Management", "snap layouts tile"), (r"AetherSnap\.undo", "Undo the last window layout", "Window Management", "snap"), (r"AetherSnap\.auto", "Free all windows", "Window Management", "float unsnap untile"), (r"AetherSnap\.tile", "Tile all windows, or free them", "Window Management", "arrange tiling"), (r"AetherSnap\.maximize", "Maximise the window, or restore it", "Window Management", "fullscreen"),
    (r"AetherSnap\.step\(\"(\w)\"\)", "Snap the window {0}", "Window Management", "half side corner move"), (r"AetherWindows\.hide", "Minimise the window", "Window Management", "hide"),
    (r"AetherImmersive\.toggle", "Immersive mode on or off", "Window Management", "fullscreen full screen"), (r"zoomfunction\(-", "Zoom out", "Display", "magnifier smaller"), (r"zoomfunction\(", "Zoom in", "Display", "magnifier larger")]


@functools.cache
def desktop_entries():
    """Installed applications: {id: {name, icon, exec, terminal, hidden}}; your own entries win."""
    out = {}
    for base in [HOME / ".local/share", *map(Path, os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":"))]:
        root = base / "applications"
        for f in sorted(root.rglob("*.desktop")) if root.is_dir() else []:
            key = str(f.relative_to(root)).replace("/", "-")[:-8]
            if key in out: continue
            c = configparser.RawConfigParser(strict=False, interpolation=None, delimiters=("=",)); c.optionxform = str
            try: c.read(f, encoding="utf-8"); e = c["Desktop Entry"]
            except (configparser.Error, KeyError, UnicodeDecodeError): continue
            if e.get("Type") != "Application": continue
            out[key] = {"id": key, "name": e.get("Name", key), "icon": e.get("Icon", ""), "exec": re.sub(r"\s*%[a-zA-Z]", "", e.get("Exec", "")).strip(), "terminal": e.get("Terminal") == "true",
                        "hidden": e.get("NoDisplay") == "true" or e.get("Hidden") == "true", "cats": e.get("Categories", ""), "path": str(f)}
    return out


def words(cmd):
    try: return shlex.split(cmd.replace("$HOME", str(HOME)))
    except ValueError: return []


def program(cmd):
    """The program a command starts, past launch helpers such as "uwsm app --" and VAR=value."""
    w = words(cmd)
    while w:
        if re.fullmatch(r"\w+=.*", w[0]) or w[0] in ("env", "exec", "setsid", "nohup"): w = w[1:]
        elif os.path.basename(w[0]) == "uwsm" and "app" in w[1:2]: w = w[w.index("--") + 1:] if "--" in w else w[2:]
        else: break
    if len(w) > 2 and os.path.basename(w[0]) in ("kitty", "alacritty", "foot") and "-e" in w: return w[w.index("-e") + 1], w[w.index("-e") + 2:]
    return (w[0], w[1:]) if w else ("", [])


def app_for(prog):
    base = os.path.basename(prog).removesuffix(".desktop")
    if not prog.endswith(".desktop") and not which(prog): return None
    best = None
    for e in desktop_entries().values():
        if e["id"] == base: return e
        w = words(e["exec"])
        if w and os.path.basename(w[0]) == base and (best is None or best["hidden"] and not e["hidden"] or len(e["exec"]) < len(best["exec"]) and e["hidden"] == best["hidden"]): best = e
    return best


def command(cmd):
    """(name, category, words, icon) for a command line."""
    prog, args = program(cmd)
    base, a = os.path.basename(prog), args[0] if args else ""
    if base == "aether-shell": return (*SHELL[args[1]], "") if a == "do" and len(args) > 1 and args[1] in SHELL else ("Switch between this shell and Noctalia", "System", "", "")
    if base == "aether-wall" and a in WALL: return WALL[a], "Display", "background picture", ""
    if base == "aether-apps": return "Open the application manager", "Applications", "install uninstall software", "aether-apps"
    if base == "aether-omen": return "Open Aether Omen, the hardware control center", "System", "temperature fans profile performance battery monitor", "aether-omen"
    if base == "aether-sonora": return ("Open or close the mini player", "Audio", "music mini player song", "aether-sonora") if a == "mini" else ("Open Aether Sonora, the music studio", "Audio", "music player spotify library equalizer lyrics", "aether-sonora")
    if base == "aether-keys":
        if a == "sound-output": return "Switch to the next sound output", "Audio", "speakers headphones device", ""
        return ("Open the quick shortcut list" if a == "quick" else "Open Aether Keys"), "System", "keyboard shortcuts keybindings manager", "aether-keys"
    if base == "noctalia": return "Noctalia: " + " ".join(args[1:]).replace("-", " "), "System", "", ""
    if base == "hyprctl" and a == "kill": return "Force-close the window you click", "Window Management", "kill frozen", ""
    if base == "hyprpicker": return "Pick a colour from the screen", "Screenshots", "color", ""
    if base == "systemctl" and a in ("suspend", "reboot", "poweroff"): return {"suspend": "Suspend", "reboot": "Restart the computer", "poweroff": "Shut down"}[a], "System", "sleep power", ""
    if base == "uwsm" and a == "stop": return "Log out", "System", "", ""
    e = app_for(prog)
    nice = {"btop": ("system monitor", "System", "task manager processes cpu"), "kitty": ("terminal", "Applications", "console shell command line"), "alacritty": ("terminal", "Applications", "console shell"), "dolphin": ("file manager", "File Management", "files folders"),
            "firefox": ("Firefox", "Applications", "web browser internet"), "brave": ("Brave", "Applications", "web browser internet"), "code": ("VS Code", "Development", "editor"), "gnome-text-editor": ("Text editor", "Applications", "notes write"), "gnome-calculator": ("Calculator", "Applications", "")}.get(base)
    if nice: return ("Open the " if nice[0][0].islower() else "Open ") + nice[0], nice[1], nice[2], e["icon"] if e else ""
    if e: return "Open " + e["name"], "Development" if "Development" in e["cats"] else "Applications", "", e["icon"]
    return "Run " + (base or "a command"), "Custom", "", ""


def workspace(w):
    w = str(w)
    if w.startswith("special"): return "the scratchpad"
    if re.fullmatch(r"\d+", w): return "workspace " + w
    if w.startswith(("m~", "r~")): return f"workspace {w[2:]} of this screen"
    return {"m+1": "the next workspace", "r+1": "the next workspace", "+1": "the next workspace", "m-1": "the previous workspace", "r-1": "the previous workspace", "-1": "the previous workspace", "emptym": "the next empty workspace", "empty": "the next empty workspace", "previous": "the last used workspace"}.get(w, "workspace " + w)


def action(name, args):
    """(name, category, words) for one of Hyprland's own actions."""
    a = args[0] if args and isinstance(args[0], dict) else {}
    W, S, N = "Window Management", "Workspaces", "Navigation"
    if name == "focus":
        if "direction" in a: return f"Focus the window {({'up': 'above', 'down': 'below'}).get(WAY.get(a['direction']), 'to the ' + WAY.get(a['direction'], '?'))}", N, "move select"
        if "workspace" in a: return "Go to " + workspace(a["workspace"]), S, "switch change desktop"
        if "monitor" in a: return "Focus another screen", N, "monitor display"
        return "Focus a window", N, ""
    if name == "window.move":
        if "direction" in a: return f"Move the window {WAY.get(a['direction'], '')}", W, "position"
        if "workspace" in a: return f"Send the window to {workspace(a['workspace'])}" + ("" if a.get("follow", True) else " and stay here"), S, "move switch desktop"
        if "monitor" in a: return "Send the window to " + {"+1": "the next screen", "-1": "the previous screen"}.get(str(a["monitor"]), "another screen"), W, "move monitor display"
        return "Move the window", W, ""
    if name == "window.resize" and a:
        x, y = a.get("x", 0), a.get("y", 0)
        return "Make the window " + ("wider" if x > 0 else "narrower" if x < 0 else "taller" if y > 0 else "shorter"), W, "resize size larger smaller"
    if name == "window.fullscreen": return ("Maximise the window", W, "full size bigger zoom") if a.get("mode") in (1, "maximized") else ("Fullscreen on or off", W, "full screen")
    if name == "layout": return {"togglesplit": "Switch between side by side and stacked"}.get(str(args[0]) if args else "", "Layout: " + str(args[0] if args else "")), W, "split tiling"
    table = {"window.close": ("Close the window", W, "quit exit app application"), "window.kill": ("Force-close the window", W, "kill quit"), "window.float": ("Float or tile the window", W, "floating tiling toggle"),
             "window.cycle_next": ("Go to the next window", W, "switch alt-tab cycle"), "window.drag": ("Move the window with the mouse", W, "drag"), "window.resize": ("Resize the window with the mouse", W, "drag size"),
             "workspace.toggle_special": ("Show or hide the scratchpad", S, "special workspace"), "window.center": ("Centre the window", W, "center middle"), "window.pin": ("Keep the window on all workspaces", W, "pin on top sticky"),
             "dpms": ("Turn the screen off or on", "Display", "monitor sleep"), "exit": ("Log out", "System", "quit hyprland"), "window.swap": ("Swap the window with another", W, ""), "group.toggle": ("Group windows into tabs", W, "tabbed"),
             "submap": ("Switch to another set of shortcuts", "System", "submap mode"), "send_shortcut": ("Send keys to a window", "Custom", ""), "global": ("Trigger a shortcut of an application", "Applications", "")}
    return table.get(name) or ("Hyprland: " + name.replace(".", " ").replace("_", " "), "Custom", "")


def code(file, line, src):
    """A function in the configuration: known ones by name, others by where they are."""
    text = linecache.getline(file or "", line or 0)
    for pattern, name, cat, w in CODE:
        m = re.search(pattern, text)
        if m: return name.format(*[{"l": "left", "r": "right", "u": "up", "d": "down"}.get(g, g) for g in m.groups()]), cat, w, text.strip()
    above = linecache.getline(file or "", (line or 1) - 1).strip()
    return (above.lstrip("- ").rstrip(".") if above.startswith("--") and 6 < len(above) < 70 else f"Custom action in {os.path.basename(file or 'the configuration')}, line {line}"), "Custom", "", text.strip()
