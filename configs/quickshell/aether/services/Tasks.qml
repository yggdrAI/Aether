pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Windows for the switcher and the overview, and the small pictures both of them and the dock keep of them.
// Hyprland's half is ~/.config/hypr/config/aether-tasks.lua: it sends the list and the key events.
Singleton {
    id: root
    property var info: ({})      // address -> { x, y, w, h, rank, full, mon }, as Hyprland last told
    property var incoming: null
    readonly property var windows: Hyprland.toplevels.values.filter(t => t.wayland && t.workspace)
        .sort((a, b) => (info[a.address]?.rank ?? 0) - (info[b.address]?.rank ?? 0))

    // ---- about one window
    function home(t: var): var { const n = t?.workspace?.name ?? "", m = n.match(/^special:min-(\d+)$/); return m ? Number(m[1]) : t?.workspace?.id > 0 ? t.workspace.id : n; } // workspace number, or a name
    function minimised(t: var): bool { return (t?.workspace?.name ?? "").startsWith("special:min-"); }
    function place(t: var): string { const h = home(t); return typeof h === "number" ? `${h}` : h.replace(/^special:?/, "") || "Scratchpad"; }
    function screenOf(t: var): string { const h = home(t); return Hyprland.workspaces.values.find(w => w.id === h)?.monitor?.name ?? t?.workspace?.monitor?.name ?? info[t?.address]?.mon ?? ""; }
    function rect(t: var): var { return info[t?.address] ?? null; }
    function aspect(t: var): real { const r = rect(t); return r && r.h > 0 ? Math.max(0.6, Math.min(2.4, r.w / r.h)) : 1.6; }
    function entry(t: var): var { return DesktopEntries.heuristicLookup(t?.wayland?.appId ?? ""); }
    function lua(code: string): void { Hyprland.dispatch(`function() ${code} end`); }
    function focus(t: var): void { if (t) lua(`AetherTasks.go("${t.address}")`); } // brings a minimised one back
    function minimise(t: var): void { lua(`AetherWindows.hide("address:0x${t.address}")`); }
    function maximise(t: var): void { lua(`AetherTasks.maximize("${t.address}")`); }
    function send(t: var, id: int): void { lua(`AetherTasks.send("${t.address}", ${id})`); }
    function shut(t: var): void { t?.wayland?.close(); }

    // Previews side by side, all equally high, in the number of rows that makes them largest
    function pack(shapes: var, width: real, height: real, gap: real, foot: real, most: real): var {
        const n = shapes.length, sum = shapes.reduce((a, b) => a + b, 0); let best = null;
        for (let rows = 1; rows <= n; rows++) {
            const lines = [[]]; let run = 0;
            for (let i = 0; i < n; i++) {
                const line = lines[lines.length - 1];
                if (line.length && lines.length < rows && run + shapes[i] / 2 > sum / rows * lines.length) lines.push([i]); else line.push(i);
                run += shapes[i];
            }
            const h = Math.min(most, (height - lines.length * foot - (lines.length - 1) * gap) / lines.length, ...lines.map(l => (width - (l.length - 1) * gap) / l.reduce((a, i) => a + shapes[i], 0)));
            if (!best || h > best.h + 1) best = { h, lines };
        }
        if (!best || best.h < 20) best = { h: 20, lines: best?.lines ?? [] };
        const at = [], h = Math.floor(best.h), tall = best.lines.length * (h + foot) + (best.lines.length - 1) * gap; let wide = 0;
        best.lines.forEach((l, r) => {
            const w = l.reduce((a, i) => a + Math.floor(shapes[i] * h), 0) + (l.length - 1) * gap; let x = (width - w) / 2; wide = Math.max(wide, w);
            for (const i of l) { const iw = Math.floor(shapes[i] * h); at[i] = { x: Math.round(x), y: Math.round((height - tall) / 2 + r * (h + foot + gap)), w: iw, h }; x += iw + gap; }
        });
        return { at, wide, tall, x: Math.round((width - wide) / 2), y: Math.round((height - tall) / 2) };
    }

    // ---- small pictures: shown at once until the window itself has been aether-captured
    property var thumbs: ({})
    property int fresh: 0
    function keep(address: string, item: Item, w: int, h: int): void {
        item.grabToImage(r => { if (windows.some(t => t.address === address)) { thumbs[address] = r; fresh++; } }, Qt.size(w, h));
    }
    function thumb(address: string): string { fresh; return thumbs[address]?.url ?? ""; }
    onWindowsChanged: { const gone = Object.keys(thumbs).filter(a => !windows.some(t => t.address === a)); if (gone.length) { gone.forEach(a => delete thumbs[a]); fresh++; } if (overview || switching) again.restart(); }
    Timer { id: again; interval: 120; onTriggered: root.refresh() } // something opened, closed or moved meanwhile
    function refresh(): void { lua("AetherTasks.refresh()"); }

    // ---- the switcher
    property bool switching: false
    property bool drawn: false   // a quick tap switches without showing anything
    property var order: []
    readonly property var choices: order.map(a => windows.find(t => t.address === a)).filter(t => t)
    property int index: 0
    onChoicesChanged: if (switching) { if (!choices.length) cancel(); else index = Math.min(index, choices.length - 1); }
    Timer { id: patience; interval: 110; onTriggered: root.drawn = true }
    function step(by: int): void { const n = choices.length; if (n) index = (index + by + n) % n; }
    function choose(): void { const t = choices[index]; cancel(); focus(t); }
    function cancel(): void { if (!switching) return; switching = false; drawn = false; patience.stop(); lua("AetherTasks.done()"); }

    // ---- the overview
    property bool overview: false
    property string selected: "" // address
    property var landing: null   // workspace that will be on screen once it closes
    function show(): void {
        if (overview) return leave(null);
        cancel(); Ui.close(); Snap.close(); Snap.assist = null;
        selected = windows.find(t => t.activated)?.address ?? windows[0]?.address ?? ""; landing = null; overview = true;
    }
    function leave(t: var): void { // to a window, or back to where things were
        if (!overview) return;
        landing = t ? home(t) : null; if (t) selected = t.address;
        overview = false; if (t) focus(t);
    }
    function visit(id: int): void { landing = id; overview = false; lua(`AetherTasks.go(${id})`); }

    Connections { target: Ui; function onPanelChanged() { if (Ui.panel) { root.cancel(); root.leave(null); } } }
    Connections {
        target: Hyprland
        function onRawEvent(e: var): void {
            if (e.name !== "custom" || !e.data.startsWith("aether-tasks ")) return;
            const p = e.data.split(" ").slice(1);
            if (p[0] === "list") root.incoming = {};
            else if (p[0] === "win" && root.incoming) { const n = p.slice(2, 8).map(Number); root.incoming[p[1]] = { x: n[0], y: n[1], w: n[2], h: n[3], rank: n[4], full: n[5], mon: p.slice(8).join(" ") }; }
            else if (p[0] === "end" && root.incoming) { root.info = root.incoming; root.incoming = null; }
            else if (p[0] === "switch") {
                root.leave(null); Ui.close(); Snap.close();
                root.order = root.windows.map(t => t.address); root.index = 0; root.drawn = false; root.switching = true;
                if (root.choices.length > 1 || Number(p[1]) < 0) root.step(Number(p[1]));
                patience.restart();
            } else if (p[0] === "step") root.step(Number(p[1]));
            else if (p[0] === "release") { if (root.switching) root.choose(); }
            else if (p[0] === "overview") root.show();
        }
    }
}
