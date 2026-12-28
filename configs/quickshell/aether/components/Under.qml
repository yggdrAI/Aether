pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What is behind the glass. Small colour maps of the wallpaper and of the windows on screen are
// kept here, and tones() works out from them what lies under any rectangle. No picture is taken
// to answer that. services/Sampler.qml fills the maps, only when something changed or is shown.
// Apps with their own process (wallpapers, applications, Aether Keys) read what the shell found.
Singleton {
    id: root
    readonly property string me: Quickshell.shellDir.split("/").pop()
    readonly property string runtime: Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")
    property bool host: false    // true in the shell, which does the sampling
    property var walls: ({})     // display -> { cols, rows, px }
    property var wins: ({})      // window address -> { cols, rows, px, time }
    property var clients: []     // visible windows, topmost first: { address, mon, x, y, w, h, cls }
    property int rev: 0          // counts up when any of these changed
    property var mood: null      // what the panel in front lies on; decides light or dark for all of them
    property var front: null     // everything on the display in use
    property var ground: null    // the wallpaper alone
    signal cut()                 // the next change of mood is not on screen yet: no need to blend

    // ---- colours under a rectangle, in screen coordinates
    function lum(p: var): real {
        const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(p[0]) + 0.7152 * f(p[1]) + 0.0722 * f(p[2]);
    }
    function at(map: var, u: real, v: real): var {
        return map.px[Math.min(map.rows - 1, Math.max(0, Math.floor(v * map.rows))) * map.cols + Math.min(map.cols - 1, Math.max(0, Math.floor(u * map.cols)))];
    }
    readonly property var plain: { // no map of the wallpaper: its main colours will do
        const list = (palette.colours ?? []).slice(0, 5); let n = 0; const out = [0, 0, 0, 1];
        list.forEach((c, i) => { const q = Qt.color(c), w = 5 - i; out[0] += q.r * w; out[1] += q.g * w; out[2] += q.b * w; n += w; });
        return n ? [out[0] / n, out[1] / n, out[2] / n, 1] : [0.1, 0.1, 0.11, 1];
    }
    function wallTones(screen: var): var { return weigh(Qt.rect(0, 0, screen.width, screen.height), screen, []); }
    function tones(area: rect, screen: var, below: string): var {
        let list = clients.filter(c => c.mon === screen?.name);
        if (below) list = list.slice(list.findIndex(c => c.address === below) + 1);
        return weigh(area, screen, list);
    }
    function weigh(area: rect, screen: var, list: var): var {
        const nx = 14, ny = 9, px = [], sx = screen?.x ?? 0, sy = screen?.y ?? 0, sw = screen?.width ?? 1920, sh = screen?.height ?? 1080, wall = walls[screen?.name];
        // Kept on the screen: panels often slide in from outside it
        const w = Math.min(sw, Math.max(1, area.width)), h = Math.min(sh, Math.max(1, area.height));
        const x = Math.max(0, Math.min(sw - w, area.x)), y = Math.max(0, Math.min(sh - h, area.y));
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
            const gx = x + w * (i + 0.5) / nx, gy = y + h * (j + 0.5) / ny, out = [0, 0, 0]; let left = 1;
            for (const c of list) {
                const u = (gx + sx - c.x) / c.w, v = (gy + sy - c.y) / c.h;
                if (u < 0 || v < 0 || u >= 1 || v >= 1 || !wins[c.address]) continue;
                const p = at(wins[c.address], u, v), a = p[3] * left;
                for (let k = 0; k < 3; k++) out[k] += p[k] * a;
                left -= a; if (left < 0.02) break;
            }
            if (left >= 0.02) { const p = wall ? at(wall, gx / sw, gy / sh) : plain; for (let k = 0; k < 3; k++) out[k] += p[k] * left; }
            px.push(out);
        }
        const mean = [0, 1, 2].map(k => px.reduce((s, p) => s + p[k], 0) / px.length);
        const sorted = px.map(p => [lum(p), p]).sort((a, b) => a[0] - b[0]);
        const soft = p => p.map((v, k) => mean[k] + (v - mean[k]) * 0.55); // the blur evens it out
        return { mean, l: 0.299 * mean[0] + 0.587 * mean[1] + 0.114 * mean[2], lo: soft(sorted[Math.floor(px.length * 0.08)][1]), hi: soft(sorted[Math.floor(px.length * 0.92)][1]) };
    }
    function same(a: var, b: var): bool {
        if (!a || !b) return a === b;
        return [...a.mean, ...a.lo, ...a.hi].every((v, i) => Math.abs(v - [...b.mean, ...b.lo, ...b.hi][i]) < 0.012);
    }

    // ---- where a panel is. Wayland does not say, but it follows from how it is anchored.
    function place(item: var, win: var): rect {
        const p = item.mapToItem(null, 0, 0), s = win?.screen;
        if (!s || win.anchors === undefined) return Qt.rect(p.x, p.y, item.width, item.height);
        const a = win.anchors, m = win.margins;
        const x = a.left ? m.left : a.right ? s.width - win.width - m.right : (s.width - win.width) / 2;
        const y = a.top ? m.top : a.bottom ? s.height - win.height - m.bottom : (s.height - win.height) / 2;
        return Qt.rect(x + p.x, y + p.y, item.width, item.height);
    }

    // ---- glass on screen now: { item, area, screen }. The first one sets the mood.
    property var shown: []
    signal opened()
    function show(item: var, area: rect, screen: var, t: var): void {
        const e = shown.find(s => s.item === item);
        if (e) { e.area = area; e.screen = screen; if (shown[0] === e) settle(t); return; }
        if (!shown.length) { cut(); settle(t); }
        shown = [...shown, { item, area, screen }];
        opened();
    }
    function hide(item: var): void { if (shown.some(s => s.item === item)) shown = shown.filter(s => s.item !== item); }
    function settle(t: var): void { if (!same(mood, t)) mood = t; }

    // ---- files
    property var palette: ({ colours: [], accent: "" })
    FileView {
        path: Quickshell.env("HOME") + "/.config/aether-shell/palette.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: try { root.palette = JSON.parse(text()); } catch (e) {}
    }
    FileView { // written by the wallpaper engine
        path: root.runtime + "/aether-wall-tones.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: try {
            const all = JSON.parse(text()), next = {};
            for (const m in all) {
                const px = [], s = all[m].px;
                for (let i = 0; i < s.length; i += 6) px.push([parseInt(s.slice(i, i + 2), 16) / 255, parseInt(s.slice(i + 2, i + 4), 16) / 255, parseInt(s.slice(i + 4, i + 6), 16) / 255, 1]);
                next[m] = { cols: all[m].cols, rows: all[m].rows, px };
            }
            for (const k in root.walls) if (k[0] === "@") next[k] = root.walls[k]; // the lock screen's own
            root.walls = next; root.rev++;
        } catch (e) {}
    }
    FileView { // written by the shell, read by the apps
        id: found
        path: root.runtime + "/aether-glass.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: if (!root.host) reload()
        onLoaded: if (!root.host) try { const t = JSON.parse(text()), m = t[root.me] ?? t.screen; if (m) root.settle(m); } catch (e) {}
    }
    property string told: ""
    function tell(all: var): void { const t = JSON.stringify(all); if (t !== told) { told = t; found.setText(t); } }
}
