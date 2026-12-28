import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.components

// Windows on their way to the dock or back: one picture for each, made when it is needed and gone right after.
// Hyprland's half (aether-motion.lua) hides and shows the real windows and does not depend on this.
Scope {
    id: root
    property var docks: []
    property var flights: [] // [{ key, way, address, x, y, w, h, screen, top }]
    property int count: 0
    function done(key: int): void { flights = flights.filter(f => f.key !== key); }
    Connections {
        target: Hyprland
        function onRawEvent(e: var): void {
            if (e.name !== "custom" || !e.data.startsWith("aether-ghost ")) return;
            const p = e.data.split(" ").slice(1), a = p[1].replace(/^0x/, "");
            root.flights = root.flights.filter(f => f.address !== a);
            if (p[0] === "drop") return;
            const n = p.slice(2, 6).map(Number), screen = Quickshell.screens.find(s => s.name === p.slice(6).join(" ")), top = Hyprland.toplevels.values.find(t => t.address === a);
            if (!screen || !top?.wayland || n.some(v => !isFinite(v))) return;
            root.flights = [...root.flights, { key: ++root.count, way: p[0], address: a, x: n[0] - screen.x, y: n[1] - screen.y, w: n[2], h: n[3], screen, top }];
        }
    }
    Variants {
        model: root.flights
        Ghost { docks: root.docks; onDone: root.done(modelData.key) }
    }
}
