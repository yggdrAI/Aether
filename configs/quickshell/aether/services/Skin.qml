import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.components

// Hands the theme to Hyprland (window borders, blur) and to the lock screen.
// The file is kept so the right colours are there at login; AetherTheme is in aether-look.lua.
Scope {
    id: root
    function hex(c: color, a: real): string { return "rgba(" + [c.r, c.g, c.b, a].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") + ")"; }
    readonly property string lua: {
        const g = Theme.still, i = g.ink, dense = Math.min(0.94, g.glass.a + 0.08);
        return `return { bar = "${hex(g.glass, dense)}", bar_inactive = "${hex(g.glass, g.glass.a)}", text = "${hex(i, 1)}", text_inactive = "${hex(i, 0.5)}", `
            + `hover = "${hex(i, 0.13)}", close = "${hex(Qt.color("#d9484f"), 0.72)}", `
            + `active = "${hex(Qt.color("#ffffff"), 0.11)}", inactive = "${hex(Qt.color("#ffffff"), 0.06)}", mark = "${hex(g.accent, 0.42)}", ink = "${hex(i, 1)}", bar_glass = ${!Theme.clear("bar")}, blur = ${Theme.blur} }\n`;
    }
    onLuaChanged: settle.restart()
    Component.onCompleted: settle.restart()
    Timer {
        id: settle
        interval: 150
        onTriggered: if (file.text() !== root.lua) { file.setText(root.lua); Hyprland.dispatch("function() if AetherTheme then AetherTheme.load() end end"); }
    }
    FileView { id: file; path: Theme.home + "hyprland-theme.lua"; blockLoading: true; blockWrites: true; atomicWrites: true; printErrors: false }

    // hyprlock cannot follow the shell, so the colours for what is on screen now are kept ready
    readonly property string lock: {
        const t = Under.front, light = Theme.lightOn(t, false), m = Theme.material("lock", t, light), i = Qt.color(light ? "#16161a" : "#f4f4f5"), a = Theme.accent, grey = a.hslSaturation < 0.1;
        const r = c => "rgba(" + [c.r, c.g, c.b].map(v => Math.round(v * 255)).join(", ") + ", " + c.a.toFixed(2) + ")", size = Theme.knob("lock", "blur");
        return ["# Written by the shell (services/Skin.qml). Change it in Wallpapers, Glass.",
            `$fill = ${r(m.fill)}`, `$edge = ${r(Qt.alpha(m.rim, Math.min(0.5, m.rim.a * 0.6)))}`, `$ink = ${r(i)}`, `$soft = ${r(Qt.alpha(i, 0.72))}`, `$field = ${r(Qt.alpha(i, 0.08))}`,
            `$accent = ${r(grey ? Qt.alpha(i, 0.55) : Qt.hsla(a.hslHue, a.hslSaturation, light ? 0.38 : 0.72, 0.8))}`, `$red = ${r(Qt.color(light ? "#c5252f" : "#ff5f66"))}`,
            `$passes = ${size > 0 ? 3 : 0}`, `$size = ${Math.max(1, size + 2)}`, `$light = ${light ? "1.0" : "0.7"}`, `$round = ${Math.round(28 * Theme.knob("lock", "radius") / 24)}`, ""].join("\n");
    }
    onLockChanged: lockLater.restart()
    Timer { id: lockLater; interval: 400; running: true; onTriggered: if (lockFile.text() !== root.lock) lockFile.setText(root.lock) }
    FileView { id: lockFile; path: Theme.home + "hyprlock-theme.conf"; blockLoading: true; atomicWrites: true; printErrors: false }

    // Dolphin and KDE's other apps: read by the "aether" style (~/.local/share/aether-files/style), also while they are open
    readonly property string files: {
        const t = Under.ground, light = Theme.lightOn(t, false), m = Theme.material("files", t, light), a = Theme.accent, i = Qt.color(light ? "#16161a" : "#f4f4f5"), grey = a.hslSaturation < 0.1;
        const h = c => "#" + [c.a, c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
        // A window lies over other windows too, not only over the wallpaper: a little denser than a panel
        const fill = Qt.alpha(m.fill, Math.max(0.45, Math.min(1, 0.74 * Theme.knob("files", "opacity"))));
        return JSON.stringify({ glass: h(fill), ink: h(i), accent: h(grey ? Qt.color(light ? "#7c808a" : "#8f939d") : Qt.hsla(a.hslHue, Math.min(0.6, a.hslSaturation), light ? 0.5 : 0.62, 1)), rim: h(Qt.alpha(i, light ? 0.12 : 0.13)), content: light ? 0.3 : 0.2, radius: Math.round(10 * Theme.knob("files", "radius") / 24) }) + "\n";
    }
    onFilesChanged: filesLater.restart()
    Timer { id: filesLater; interval: 400; running: true; onTriggered: if (filesFile.text() !== root.files) filesFile.setText(root.files) }
    FileView { id: filesFile; path: Theme.home + "files.json"; blockLoading: true; atomicWrites: true; printErrors: false }
}
