pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Which displays show an immersive window (Super+F11). Hyprland's half decides and says so
// in "aether-immersive" events: ~/.config/hypr/config/aether-immersive.lua
Singleton {
    id: root
    property var shown: ({}) // display name -> window address
    function on(screen: string): bool { return shown[screen] !== undefined; }
    function window(screen: string): var { const a = shown[screen]; return a ? Hyprland.toplevels.values.find(t => "0x" + t.address === a)?.wayland ?? null : null; }
    function toggle(): void { Hyprland.dispatch("function() AetherImmersive.toggle() end"); }
    function read(line: string): void {
        const next = {};
        for (const p of line.trim().split(" ")) { const i = p.lastIndexOf("="); if (i > 0) next[p.slice(0, i)] = p.slice(i + 1); }
        shown = next;
    }
    Connections {
        target: Hyprland
        function onRawEvent(e: var): void { if (e.name === "custom" && e.data.startsWith("aether-immersive")) root.read(e.data.slice(14)); }
    }
    // Where things stand when the shell starts
    FileView { path: Quickshell.env("XDG_RUNTIME_DIR") + "/aether-immersive"; blockLoading: true; printErrors: false; onLoaded: root.read(text().split("\n")[0]) }
}
