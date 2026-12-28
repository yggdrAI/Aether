import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components

// Fills Under with small colour maps of the windows on screen. It lives in the first status bar,
// because a picture can only be taken by an item in a visible window.
//   When: the window in front or the workspace changes, windows open, close or move, and
//   while a panel is open every 1.5 s. With no panel open and nothing changing it does nothing.
//   Cost: one copy of a window, shrunk by the graphics chip to at most 96 x 96 pixels.
Item {
    id: root
    visible: true
    readonly property var apps: ["aether-wall", "aether-apps", "aether-keys"] // glass windows of our own
    readonly property bool appOpen: Under.clients.some(c => apps.includes(c.cls))
    Component.onCompleted: { Under.host = true; poke(); }

    // ---- when
    Connections {
        target: Hyprland
        function onRawEvent(e: var): void {
            if (e.name === "openwindow") root.tries = 0;
            if (["activewindowv2", "workspacev2", "focusedmonv2", "openwindow", "closewindow", "movewindowv2", "changefloatingmode", "fullscreen", "activespecial", "monitoraddedv2", "monitorremovedv2", "minimized", "pin"].includes(e.name)) root.poke();
            if (e.name === "closewindow") { const a = e.data.trim(); if (Under.wins[a]) { const n = Object.assign({}, Under.wins); delete n[a]; Under.wins = n; } }
        }
    }
    Connections { target: Under; function onOpened() { ask.restart(); } }
    Timer { interval: Under.shown.length ? 1500 : 4000; repeat: true; running: Under.shown.length > 0 || root.appOpen; onTriggered: root.poke() }
    function poke(): void { ask.restart(); }
    Timer { id: ask; interval: 60; onTriggered: { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); answer.restart(); } }
    Timer { id: answer; interval: 50; onTriggered: root.arrange() }

    // ---- which windows are visible, topmost first
    property string shape: ""
    function arrange(): void {
        const list = [];
        for (const m of Hyprland.monitors.values) {
            const ws = m.activeWorkspace?.id, special = m.lastIpcObject?.specialWorkspace?.id || 0;
            const here = Hyprland.toplevels.values.filter(t => { const o = t.lastIpcObject; return o?.at && o.mapped !== false && !o.hidden && o.size[0] > 1 && (o.workspace?.id === ws || o.pinned && o.monitor === m.id || special !== 0 && o.workspace?.id === special); });
            const rank = o => (special !== 0 && o.workspace.id === special ? 0 : 8) + (o.fullscreen >= 2 ? 0 : o.pinned ? 1 : o.floating ? 2 : 3);
            here.sort((a, b) => rank(a.lastIpcObject) - rank(b.lastIpcObject) || a.lastIpcObject.focusHistoryID - b.lastIpcObject.focusHistoryID);
            for (const t of here) { const o = t.lastIpcObject; list.push({ address: t.address, mon: m.name, x: o.at[0], y: o.at[1], w: o.size[0], h: o.size[1], cls: o.class, top: t }); }
        }
        const s = JSON.stringify(list.map(c => [c.address, c.mon, c.x, c.y, c.w, c.h]));
        if (s !== shape) { shape = s; Under.clients = list; changed(); }
        request();
    }
    function hit(c: var, area: rect, screen: var): bool {
        const x = area.x + screen.x, y = area.y + screen.y;
        return c.mon === screen.name && c.x < x + area.width && c.x + c.w > x && c.y < y + area.height && c.y + c.h > y;
    }
    function request(): void {
        const now = Date.now(), old = (c, ms) => now - (Under.wins[c.address]?.time ?? 0) > ms, next = [];
        const add = c => { if (c.top?.wayland && !next.includes(c.address)) next.push(c.address); };
        for (const c of Under.clients) {
            if (Under.shown.some(s => s.screen && hit(c, s.area, s.screen))) { if (old(c, 1200)) add(c); }
            else if (!Under.wins[c.address] || appOpen && old(c, 3500)) add(c);
        }
        const front = Under.clients.find(c => c.address === Hyprland.activeToplevel?.address);
        if (front && old(front, 6000)) add(front);
        queue = next; if (!current) take();
        // A window that has only just opened may have nothing to show yet
        const bare = Under.clients.some(c => !Under.wins[c.address]);
        if (!bare) tries = 0; else if (tries < 8) { tries++; again.restart(); }
    }

    property int tries: 0
    Timer { id: again; interval: 250; onTriggered: root.request() }

    // ---- one small picture after the other
    property var queue: []
    property var current: null
    readonly property int cols: 96
    readonly property real rows: current ? Math.max(4, Math.min(192, Math.round(cols * current.h / current.w))) : 54
    function take(): void {
        const a = queue[0]; queue = queue.slice(1);
        current = a ? Under.clients.find(c => c.address === a) ?? null : null;
        if (current) { shot.captureSource = current.top.wayland; late.restart(); if (shot.hasContent) arrive.restart(); }
        else if (queue.length) take();
        else { shot.captureSource = null; late.stop(); }
    }
    function done(): void { late.stop(); arrive.stop(); shot.captureSource = null; current = null; next.restart(); }
    Timer { id: next; interval: 1; onTriggered: if (!root.current) root.take() }
    Timer { id: late; interval: 350; onTriggered: root.done() }
    Timer { id: arrive; interval: 34; onTriggered: root.read() }
    Item {
        id: probe
        width: root.cols; height: root.rows; y: 200; clip: true
        ScreencopyView { id: shot; anchors.fill: parent; onHasContentChanged: if (hasContent) arrive.restart() }
    }
    Canvas {
        id: reader
        width: root.cols; height: root.rows; y: 420
        renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        property url picture
        property string owner
        property var keep: null // the grab must live until it is read
        onImageLoaded: requestPaint()
        onPaint: {
            if (picture == "" || !isImageLoaded(picture)) return;
            const c = getContext("2d"), w = width, h = height;
            c.clearRect(0, 0, w, h); c.drawImage(picture, 0, 0, w, h);
            const d = c.getImageData(0, 0, w, h).data;
            unloadImage(picture); picture = ""; keep = null;
            root.store(owner, d, w, h); root.done();
        }
    }
    function read(): void {
        if (!current || !shot.hasContent || reader.picture != "") return;
        const who = current.address;
        if (!probe.grabToImage(r => { reader.owner = who; reader.keep = r; reader.picture = r.url; reader.loadImage(r.url); reader.requestPaint(); }, Qt.size(cols, rows))) done();
    }
    function store(address: string, d: var, w: int, h: int): void {
        const n = 4, cols = Math.floor(w / n), rows = Math.max(1, Math.floor(h / n)), px = []; let seen = 0;
        for (let j = 0; j < rows; j++) for (let i = 0; i < cols; i++) {
            let r = 0, g = 0, b = 0, a = 0;
            for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { const o = ((j * n + y) * w + i * n + x) * 4, q = d[o + 3]; r += d[o] * q; g += d[o + 1] * q; b += d[o + 2] * q; a += q; }
            seen += a; px.push(a ? [r / a / 255, g / a / 255, b / a / 255, a / (n * n * 255)] : [0, 0, 0, 0]);
        }
        if (!seen) return; // nothing was drawn yet
        const was = Under.wins[address], next = Object.assign({}, Under.wins);
        next[address] = { cols, rows, px, time: Date.now() };
        Under.wins = next;
        // A cursor or a line of text is no reason to look at everything again
        if (!was || was.px.length !== px.length || px.some((p, i) => Math.abs(p[0] - was.px[i][0]) + Math.abs(p[1] - was.px[i][1]) + Math.abs(p[2] - was.px[i][2]) > 0.09)) changed();
    }

    // ---- tell the others
    function changed(): void { tellAll.restart(); Under.rev++; }
    Connections { target: Under; function onWallsChanged() { tellAll.restart(); } function onShownChanged() { if (!Under.shown.length) tellAll.restart(); } }
    Timer {
        id: tellAll; interval: 40
        onTriggered: {
            const screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
            if (!screen) return;
            const whole = Qt.rect(0, 0, screen.width, screen.height);
            const round = t => ({ mean: t.mean.map(v => +v.toFixed(3)), l: +t.l.toFixed(3), lo: t.lo.map(v => +v.toFixed(3)), hi: t.hi.map(v => +v.toFixed(3)) });
            const all = { screen: round(Under.tones(whole, screen, "")) };
            for (const c of Under.clients) if (root.apps.includes(c.cls) && !all[c.cls]) {
                const s = Quickshell.screens.find(q => q.name === c.mon); if (!s) continue;
                all[c.cls] = round(Under.tones(Qt.rect(c.x - s.x, c.y - s.y, c.w, c.h), s, c.address));
            }
            Under.tell(all);
            const g = Under.wallTones(screen); if (!Under.same(Under.ground, g)) Under.ground = g;
            if (!Under.shown.length) { Under.settle(all.screen); if (!Under.same(Under.front, all.screen)) Under.front = all.screen; }
        }
    }
}
