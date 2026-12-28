import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Entry points for keyboard shortcuts (called by the aether-shell script)
Scope {
    id: root
    required property var polkit
    IpcHandler {
        target: "shell"
        function toggle(panel: string): void { if (panel === "center") Ui.openCenter(""); else if (panel === "control") Ui.openControl(""); else Ui.show(panel); }
        function switcher(): void { Tasks.lua("AetherTasks.step(1)"); }
        function overview(): void { Tasks.lua("AetherTasks.overview()"); }
        function close(): void { Ui.close(); }
        function status(): string { return `panel=${Ui.panel} notifications=${Notifs.history.length} unread=${Notifs.unread} dnd=${Notifs.dnd} brightness=${Brightness.value.toFixed(2)} clipboard=${Clipboard.items.length} night=${NightLight.active} polkit=${root.polkit.registered}`; }
        function flyout(kind: string, x: real): void { Ui.toggleFlyout(kind, x); }
        function control(page: string): void { Ui.openControl(page); }
        function record(): void { Recorder.toggle(); }
        function dnd(): void { Notifs.toggleDnd(); }
        function nightlight(): void { NightLight.toggle(); }
        function clear_notifications(): void { Notifs.clearAll(); }
    }
    IpcHandler {
        target: "launcher"
        function toggle(): void { Ui.toggleLauncher(); }
        function search(text: string): void { Ui.query = text; Ui.panel = "launcher"; }
    }
    IpcHandler { // used by the application manager
        target: "apps"
        function launch(id: string): void { Apps.launch(DesktopEntries.byId(id)); }
        function pin(id: string): void { Apps.togglePin(id); }
        function flip(list: string, id: string): void { if (["favourites", "hidden"].includes(list)) Apps.flip(list, id); }
        function focus(id: string): void { for (const a of Apps.dock) { const w = a.windows.find(w => DesktopEntries.heuristicLookup(w.appId)?.id === id || w.appId === id); if (w) return Compositor.focusWindow(w); } }
    }
    IpcHandler {
        target: "theme"
        function set(mode: string): string { return Theme.setMode(mode) ? "" : "Modes: " + Theme.modes.map(m => m[0]).join(", "); }
        function get(): string { return Theme.mode; }
    }
    IpcHandler { // aether-shell motion …
        target: "motion"
        function get(): string { return JSON.stringify({ on: Theme.motionOn, preset: Theme.look, reduced: Theme.reduced, saving: Theme.eco, speed: Theme.dial("speed"), intensity: Theme.dial("intensity"), spring: Theme.dial("spring"), shadow: Theme.dial("shadow"), stagger: Theme.dial("stagger"), parallax: Theme.dial("parallax"), windows: Theme.dial("windows"), minimise: Theme.dial("minimise"), workspaces: Theme.dial("workspaces"), dock: Theme.dial("dock"), launcher: Theme.dial("launcher"), panels: Theme.dial("panels"), notices: Theme.dial("notices"), menus: Theme.dial("menus"), eco: Theme.dial("eco") }); }
        function set(key: string, value: string): string {
            if (key === "preset") return Theme.pick(value) ? "" : "Presets: " + Object.keys(Theme.looks).join(", ");
            const v = value === "on" || value === "true" ? true : value === "off" || value === "false" ? false : value !== "" && isFinite(Number(value)) ? Number(value) : value;
            return Theme.tune(key, v) ? "" : Theme.styles[key] ? `${key}: ${Theme.styles[key].join(", ")}` : Theme.dials[key] ? `${key}: ${Theme.dials[key].join(" to ")}` : "Settings: on, reduced, stagger, parallax (on or off), " + [...Object.keys(Theme.dials), ...Object.keys(Theme.styles)].join(", ");
        }
    }
    IpcHandler { target: "glass"; function status(): string { return JSON.stringify({ light: Theme.light, mood: Under.mood, shown: Under.shown.map(s => [s.item.part, s.area.x, s.area.y, s.area.width, s.area.height, s.item.tones?.l]), windows: Under.clients.map(c => [c.address, c.cls, c.x, c.y, c.w, c.h, Under.wins[c.address]?.px.length ?? 0]), rev: Under.rev }); } }
    IpcHandler { target: "dock"; function peek(): void { Ui.peekDock(); } }
    IpcHandler {
        target: "keys"
        function volume_up(): void { Audio.setVolume(Audio.volume + 0.05); }
        function volume_down(): void { Audio.setVolume(Audio.volume - 0.05); }
        function volume_mute(): void { Audio.toggleMute(); }
        function mic_mute(): void { Audio.toggleMic(); }
        function brightness_up(): void { Brightness.step(0.05); }
        function brightness_down(): void { Brightness.step(-0.05); }
        function play(): void { Media.toggle(); }
        function next(): void { Media.next(); }
        function previous(): void { Media.previous(); }
    }
}
