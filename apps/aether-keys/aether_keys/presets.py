"""Profiles that come with Aether Keys. Nothing here is applied until you have seen the list and chosen."""
A = lambda keys, kind, name=None, **p: {"keys": keys, "type": kind, "params": p, "name": name}
OFF = lambda keys, why: {"keys": keys, "off": True, "name": why}
BUILTIN = [  # id, title, note, shortcuts
    ("default", "Default", "Your configuration files exactly as they are, without any change from Aether Keys", []),
    ("windows", "Windows-style", "Familiar keys for people coming from Windows", [
        A("super+e", "app", "Open the file manager", id="org.kde.dolphin"), A("super+r", "panel", "Run: open the application launcher", what="launcher"), A("super+d", "window", what="desktop"), A("super+l", "power", what="lock"), A("super+tab", "window-switcher", "Window overview"),
        A("alt+tab", "window", "Switch between windows", what="next"), A("super+left", "snap", dir="left"), A("super+right", "snap", dir="right"), A("super+up", "snap", dir="up"), A("super+down", "snap", dir="down"), A("super+i", "panel", what="apps"),
        A("super+a", "panel", what="center"), A("super+v", "panel", what="clipboard"), A("super+shift+s", "shot", what="shot-region"), A("alt+f4", "window", what="close"), A("ctrl+shift+escape", "command", "Open the system monitor", cmd="btop", terminal=True)]),
    ("macos", "macOS-style", "Super in the place of Command", [
        A("super+space", "panel", what="launcher"), A("super+q", "window", "Close the application's window", what="close"), A("super+w", "window", what="close"), A("super+tab", "window-switcher", "Switch applications"), A("super+shift+3", "shot", what="shot-full"),
        A("super+shift+4", "shot", what="shot-region"), A("super+m", "window", what="minimise"), A("super+ctrl+f", "window", what="fullscreen"), A("super+ctrl+q", "power", what="lock"), A("super+ctrl+space", "panel", what="emoji")]),
    ("gaming", "Gaming", "Turns off keys that interrupt a game when pressed by accident", [
        OFF("alt+tab", "Alt + Tab goes to the game"), OFF("super+q", "No accidental closing"), OFF("super+escape", "No accidental force-close"), OFF("super+m", "No accidental minimising"), OFF("super+space", "No launcher over the game"), OFF("ctrl+shift+escape", "No system monitor"), OFF("super+l", "No accidental locking"),
        A("super+shift+q", "window", what="close"), A("super+f12", "window", what="immersive")]),
    ("productivity", "Productivity", "Quick ways to the things used all day", [
        A("super+n", "panel", "Notifications and control centre", what="center"), A("super+b", "app", "Open the browser", id="brave-browser"), A("super+o", "app", "New note", id="org.gnome.TextEditor"), A("super+ctrl+up", "window", what="center"), A("super+ctrl+p", "window", what="pin"),
        A("super+ctrl+t", "window", what="tile"), A("super+ctrl+minus", "resize", dir="left", px=80), A("super+ctrl+equal", "resize", dir="right", px=80), A("super+grave", "workspace", to="previous")]),
    ("development", "Development", "Editors, terminals and room to work", [
        A("super+shift+c", "app", id="code-oss"), A("super+shift+return", "command", "Open a floating terminal", cmd="kitty", float=True), A("super+shift+e", "app", "Open the file manager", id="org.kde.dolphin"), A("super+shift+m", "command", "Open the system monitor", cmd="btop", terminal=True, float=True),
        A("super+shift+d", "app", "Compare files with Meld", id="org.gnome.Meld"), A("super+grave", "workspace", to="previous"), A("super+ctrl+minus", "resize", dir="left", px=80), A("super+ctrl+equal", "resize", dir="right", px=80)]),
    ("custom", "Custom", "Your own changes", []),
]
TEMPLATE = {b[0]: b[3] for b in BUILTIN}
