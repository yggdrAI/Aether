pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Snap layouts, the shell's half. Hyprland's half is ~/.config/hypr/config/aether-snap.lua:
// it places the windows and sends "aether-snap ..." events; this knows the layouts and draws.
Singleton {
    id: root
    // Zones are [x, y, width, height] as shares of the screen; add a layout by adding a line
    readonly property real t: 1 / 3
    readonly property var layouts: [
        { name: "Maximise", zones: [[0, 0, 1, 1]] },
        { name: "Left and right", zones: [[0, 0, .5, 1], [.5, 0, .5, 1]] },
        { name: "Top and bottom", zones: [[0, 0, 1, .5], [0, .5, 1, .5]] },
        { name: "Four quarters", zones: [[0, 0, .5, .5], [.5, 0, .5, .5], [0, .5, .5, .5], [.5, .5, .5, .5]] },
        { name: "Three equal columns", zones: [[0, 0, t, 1], [t, 0, t, 1], [2 * t, 0, t, 1]] },
        { name: "Wide centre", zones: [[0, 0, .25, 1], [.25, 0, .5, 1], [.75, 0, .25, 1]] },
        { name: "Large left", zones: [[0, 0, .6, 1], [.6, 0, .4, .5], [.6, .5, .4, .5]] },
        { name: "Large right", zones: [[.4, 0, .6, 1], [0, 0, .4, .5], [0, .5, .4, .5]] }]
    readonly property var all: [...layouts, ...store.custom.map((z, i) => ({ name: `Saved ${i + 1}`, zones: z, saved: i }))]

    property var menu: null     // { address, x, y, keys }: the open layout menu
    property bool held: false   // pointer is inside it
    property string zone: ""    // part of the screen a dragged window would take
    property string zoneMonitor: ""
    property var assist: null   // { workspace, monitor, inside: [address], zones: [{ index, x, y, w, h }] }

    function call(code: string): void { Hyprland.dispatch(`function() ${code} end`); }
    function lua(zones: var): string { return "{" + zones.map(z => "{" + z.map(v => v.toFixed(5)).join(",") + "}").join(",") + "}"; }
    function apply(zones: var, i: int): void {
        const a = menu?.address ?? "";
        close();
        if (zones.length === 1 && zones[0][2] > 0.99 && zones[0][3] > 0.99) call(`AetherSnap.maximize("${a}", true)`);
        else call(`AetherSnap.apply("${a}", ${lua(zones)}, ${i + 1})`);
    }
    // The best fit for however many windows are here
    function arrange(): void {
        const id = Hyprland.focusedWorkspace?.id, n = Hyprland.toplevels.values.filter(w => w.workspace?.id === id).length;
        close();
        if (n > 4) call("AetherSnap.tile(true)"); else if (n > 0) call(`AetherSnap.arrange(${lua(layouts[[0, 0, 1, 6, 3][n]].zones)})`);
    }
    function auto(): void { close(); call("AetherSnap.auto()"); }
    function tile(): void { close(); call("AetherSnap.tile()"); }
    function undo(): void { close(); call("AetherSnap.undo()"); }
    function saveCurrent(): void { call("AetherSnap.export()"); }
    function fill(address: string, i: int): void { if (assist) call(`AetherSnap.fill("${address}", ${assist.workspace}, ${i})`); }
    function close(): void { menu = null; held = false; closing.stop(); }
    function add(zones: var): void {
        const same = z => JSON.stringify(z.map(q => q.map(v => Math.round(v * 100))).sort());
        if (zones.length < 2 || [...layouts.map(l => l.zones), ...store.custom].some(z => same(z) === same(zones))) return;
        store.custom = [...store.custom, zones].slice(-8); file.writeAdapter();
    }
    function remove(i: int): void { store.custom = store.custom.filter((z, k) => k !== i); file.writeAdapter(); }
    // A free rectangle, plus the zones that cover what it leaves over
    function around(x: real, y: real, w: real, h: real): var {
        const e = 0.001, out = [[x, y, w, h]];
        if (x > e) out.push([0, 0, x, 1]);
        if (x + w < 1 - e) out.push([x + w, 0, 1 - x - w, 1]);
        if (y > e) out.push([x, 0, w, y]);
        if (y + h < 1 - e) out.push([x, y + h, w, 1 - y - h]);
        return out;
    }

    Timer { id: closing; interval: 280; onTriggered: if (!root.held && !root.menu?.keys) root.close() }
    onHeldChanged: held ? closing.stop() : closing.restart()
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void {
            if (event.name !== "custom" || !event.data.startsWith("aether-snap ")) return;
            const p = event.data.split(" ").slice(1);
            if (p[0] === "menu") {
                if (p[2] === "keys" && root.menu) return root.close();
                Ui.close(); root.assist = null; closing.stop();
                root.menu = { address: p[1], keys: p[2] === "keys", x: Number(p[2]) || 0, y: Number(p[3]) || 0 };
            } else if (p[0] === "unhover") { if (root.menu && !root.menu.keys) closing.restart(); }
            else if (p[0] === "zone") { root.zone = p[1] === "none" ? "" : p[1]; if (p[2]) root.zoneMonitor = p[2]; }
            else if (p[0] === "assist-done") root.assist = null;
            else if (p[0] === "assist") root.assist = { workspace: Number(p[1]), monitor: p[2], inside: (p[4] ?? "").split(","), zones: p[3].split(";").map(s => { const [i, r] = s.split(":"), [x, y, w, h] = r.split(",").map(Number); return { index: Number(i), x, y, w, h }; }) };
            else if (p[0] === "save") root.add(p[1].split(";").map(z => z.split(",").map(Number)));
        }
        function onFocusedWorkspaceChanged(): void { root.close(); root.assist = null; }
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/aether-shell/layouts.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: reload()
        JsonAdapter { id: store; property var custom: [] }
    }
}
