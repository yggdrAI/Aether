//@ pragma UseQApplication
//@ pragma AppId aether-wall
import QtQuick
import Quickshell
import Quickshell.Io
import qs.engine
import qs.render
import qs.ui
import qs.components
import Quickshell.Services.UPower

ShellRoot {
    id: root
    Variants { model: Quickshell.screens; Surface {} }
    // The manager is built when opened and released after closing
    LazyLoader {
        id: manager
        active: Nav.open
        Manager {}
    }
    LockWall {}
    Binding { target: Theme; property: "onBattery"; value: UPower.onBattery }
    Timer { interval: 1500; running: true; onTriggered: Engine.start() }
    IpcHandler {
        target: "wall"
        function open(section: string): void { if (Nav.open && !section) Nav.open = false; else { if (section) Nav.go(section); Nav.open = true; } }
        function next(): void { Engine.move(1, false); }
        function prev(): void { Engine.move(-1, false); }
        function random(): void { Engine.move(1, true); }
        function live(): void { Engine.toggleLive(); }
        function slideshow(): void { Engine.toggleShows(); }
        function pause(): void { Engine.paused = !Engine.paused; }
        function mute(): void { Config.edit(c => { c.mute = !c.mute; }); }
        function set(path: string, ws: string): string {
            if (!Library.byPath[path] || Library.byPath[path].kind === "broken") return "Not in the library. Import it first: aether-wall import FILE";
            Engine.assign([ws ? (ws === "*" ? "*:*" : `*:${ws}`) : Engine.targetKey(Engine.monitor, Engine.workspace)], { type: "wallpaper", id: path }); return "";
        }
        function exportCollections(path: string): string { return Engine.exportCollections(path); }
        function importCollections(path: string): string { return Engine.importCollections(path); }
        function status(): string {
            const c = Config.c;
            return [`live=${c.live} slideshows=${c.slideshow.paused ? "paused" : "running"} paused=${Engine.paused} locked=${Engine.locked} resting=${Engine.resting} muted=${c.mute} converting=${Library.converting || "-"}`,
                ...Object.entries(Engine.showing).map(([m, s]) => `${m}: workspace ${s.ws}, ${s.path} (${Engine.describe(c.assign[s.key])}, from ${s.key})`)].join("\n");
        }
    }
}
