//@ pragma AppId aether-capture-select
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.ui

// The selection: it lies over a still picture of the screen, so what you choose is the moment you pressed the key.
// It starts for one choice and ends with it. Coordinates are those of the desktop, across all screens.
ShellRoot {
    id: root
    readonly property string rt: Quickshell.env("AETHER_CAPTURE_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR") + "/aether-capture"
    readonly property var job: { try { return JSON.parse(file.text()); } catch (e) { return ({ frames: [], targets: [], conf: {} }); } }
    FileView { id: file; path: root.rt + "/job.json"; blockLoading: true }
    readonly property string what: job.what ?? "shot"
    readonly property bool still: (job.conf.motion ?? 1) <= 0
    readonly property color acc: job.conf.accent ?? "#bcd6ff"
    property rect sel: Qt.rect(0, 0, 0, 0)
    readonly property bool has: sel.width >= 1 && sel.height >= 1
    property bool set: false           // let go: now it can be moved, resized and confirmed
    property var win: null             // what is under the pointer, or the chosen one; null means the whole screen
    property var targets: job.targets ?? []
    property var parts: []             // found in the still picture; they come a moment later
    property int depth: 0              // turned with the wheel: further in, or further out
    property int owner: -1
    property bool gone: false
    property real mx: -1
    property real my: -1
    readonly property rect all: { let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9; for (const f of job.frames) { x0 = Math.min(x0, f.x); y0 = Math.min(y0, f.y); x1 = Math.max(x1, f.x + f.w); y1 = Math.max(y1, f.y + f.h); } return Qt.rect(x0, y0, x1 - x0, y1 - y0); }
    function within(t: var, x: real, y: real): bool { return x >= t.x && x < t.x + t.w && y >= t.y && y < t.y + t.h; }
    // Everything under this point, from the outside in. "best" is what one most likely means.
    function chain(x: real, y: real): var {
        const l = targets;
        for (let i = 0; i < l.length; i++) { const t = l[i]; if (!within(t, x, y)) continue; const p = parts.filter(q => q.of === i && within(q, x, y)); if (t.veil && !p.length) continue; // seen through: what lies below it counts
            const all = t.veil ? p : [t].concat(p); let best = 0; if (!t.veil) all.forEach((q, k) => { if (q.up) best = k; }); return { of: i, all, best }; }
        return { of: -1, all: [], best: -1 };
    }
    function look(step: int): void {
        if (set || has || mx < all.x) return; const c = chain(mx, my); if (c.of !== owner) { owner = c.of; if (depth < 0) depth = 0; }
        let k = Math.max(-1, Math.min(c.all.length - 1, c.best + depth)); if (step) { k = Math.max(-1, Math.min(c.all.length - 1, k + step)); depth = k - c.best; } win = k < 0 ? null : c.all[k];
    }
    readonly property var kinds: ({ window: ["app-window", "Window"], dialog: ["message-square", "Dialog"], file: ["folder-open", "File dialog"], menu: ["menu", "Menu"], tip: ["message-square", "Tooltip"], panel: ["panel-top", "Panel"], float: ["message-square", "Dialog or menu"], part: ["square", "Part"], picture: ["image", "Picture"] })
    readonly property var about: { if (!win) return ["monitor", "Whole screen", ""]; const k = kinds[win.kind] ?? kinds.window, home = win.of !== undefined ? targets[win.of]?.name ?? "" : win.name ?? ""; return [k[0], k[1], home]; }

    // ---- The movement. "goal" is the truth and changes at once; "shown" is what you see. The distance between the two
    // runs out like a damped spring that keeps its speed when the goal changes on the way, so it never stops or jumps.
    // While you drag, the goal follows the pointer itself: the edge is always under it.
    readonly property var goal: { if (has) return [sel.x, sel.y, sel.x + sel.width, sel.y + sel.height, 0]; if (win) return [win.x, win.y, win.x + win.w, win.y + win.h, win.of !== undefined ? win.r : win.id || win.round !== undefined ? win.round ?? job.round ?? 0 : win.kind === "menu" || win.kind === "tip" ? 8 : 14];
        const f = job.frames.find(f => mx >= f.x && mx < f.x + f.w && my >= f.y && my < f.y + f.h) ?? job.frames[0]; return f ? [f.x, f.y, f.x + f.w, f.y + f.h, 0] : [0, 0, 0, 0, 0]; }
    property var shown: [0, 0, 0, 0, 0]
    property var was: null
    property var off: [0, 0, 0, 0, 0]
    property var speed: [0, 0, 0, 0, 0]
    property bool grab: false          // the pointer holds an edge
    onGoalChanged: {
        if (what === "color") return; if (!was || still) { off = still ? [0, 0, 0, 0, 0] : [-14, -14, 14, 14, 0]; speed = [0, 0, 0, 0, 0]; }
        else if (!grab) off = goal.map((g, i) => shown[i] - g);
        was = goal; put(); if (!still) run.running = true;
    }
    onGrabChanged: if (grab && !still) off = goal.map((g, i) => shown[i] - g)
    function put(): void { shown = goal.map((g, i) => g + off[i]); }
    FrameAnimation { id: run; running: false
        onTriggered: { const dt = Math.min(0.034, Math.max(0.001, frameTime)), k = 25 / (0.55 + 0.45 * (root.job.conf.motion ?? 1)), e = Math.exp(-k * dt), o = [], v = []; let calm = true;
            for (let i = 0; i < 5; i++) { const x = root.off[i], t = (root.speed[i] + k * x) * dt; o.push((x + t) * e); v.push((root.speed[i] - k * t) * e); if (Math.abs(o[i]) > 0.08 || Math.abs(v[i]) > 4) calm = false; }
            root.off = calm ? [0, 0, 0, 0, 0] : o; root.speed = calm ? [0, 0, 0, 0, 0] : v; root.put(); if (calm) running = false; } }
    Component.onCompleted: { const m = job.mouse; if (m && m[0] !== null && m[0] !== undefined) { mx = m[0]; my = m[1]; look(0); } ready = true; }
    property bool ready: false
    function hold(r: rect): rect { const x = Math.max(all.x, Math.min(all.x + all.width - r.width, r.x)), y = Math.max(all.y, Math.min(all.y + all.height - r.height, r.y)); return Qt.rect(Math.round(x), Math.round(y), Math.round(r.width), Math.round(r.height)); }
    function finish(action: string): void {
        if (gone || !has) return; gone = true;
        sock.write(JSON.stringify({ do: "pick", job: job.id, rect: [sel.x, sel.y, sel.width, sel.height], action, window: win && set ? win.id ?? "" : "" }) + "\n"); sock.flush(); bye.start();
    }
    readonly property string first: what === "shot" ? job.action || "save" : what
    function let_go(): void { set = true; if (what === "color" || what === "text" || !(job.conf.quick ?? true) && what === "shot") finish(first); }
    Socket { id: sock; path: root.rt + ".sock"; connected: true; onConnectedChanged: if (connected) { write(JSON.stringify({ do: "parts", job: root.job.id, rid: "parts" }) + "\n"); flush(); met = true; } else if (met && !root.gone) Qt.quit(); property bool met: false // without the service nothing could be saved
        parser: SplitParser { onRead: t => { let a = null; try { a = JSON.parse(t); } catch (e) {} if (a?.rid !== "parts") { Qt.quit(); return; } const d = a.data ?? [], f = d.filter(q => q.fix !== undefined); if (f.length) { const l = root.targets.slice(); for (const q of f) l[q.fix] = Object.assign({}, l[q.fix], { x: q.x, y: q.y, w: q.w, h: q.h, round: q.round }); root.targets = l; } root.parts = d.filter(q => q.of !== undefined); root.look(0); } } }
    // Off the screen at once; the process stays a moment longer so that its request is surely sent
    Timer { id: bye; interval: 400; onTriggered: Qt.quit() }
    readonly property var actions: what === "shot" ? [["save", "save", "Save", "Enter"], ["copy", "copy", "Copy", "Ctrl+C"], ["edit", "pencil-ruler", "Edit", "E"], ["pin", "pin", "Pin", "P"], ["text", "scan-text", "Read text or code", "T"], ["record", "video", "Record this area", "R"], ["gif", "film", "GIF of this area", "G"]] : what === "gif" ? [["gif", "film", "Record GIF", "Enter"]] : [["record", "video", "Record", "Enter"]]

    Variants {
        model: root.job.frames
        PanelWindow {
            id: w
            required property var modelData
            readonly property var f: modelData
            screen: Quickshell.screens.find(s => s.name === f.name) ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"; visible: !root.gone
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "aether-capture-select"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            readonly property rect s: Qt.rect(root.sel.x - f.x, root.sel.y - f.y, root.sel.width, root.sel.height)
            readonly property bool here: root.mx >= f.x && root.mx < f.x + f.w && root.my >= f.y && root.my < f.y + f.h
            Item {
                id: scene; anchors.fill: parent; focus: true; Component.onCompleted: forceActiveFocus()
                Image { id: shot; anchors.fill: parent; source: O.url(w.f.file); cache: false; smooth: false }
                // Dimmed around the choice, untouched inside
                ShaderEffect {
                    anchors.fill: parent; visible: root.what !== "color"; opacity: 0; Component.onCompleted: opacity = 1; Behavior on opacity { NumberAnimation { duration: root.still ? 1 : 160; easing.type: Easing.OutCubic } }
                    fragmentShader: Qt.resolvedUrl("shaders/focus.frag.qsb"); readonly property vector2d size: Qt.vector2d(width, height); readonly property vector2d pad0: Qt.vector2d(0, 0)
                    readonly property vector4d hole: Qt.vector4d(root.shown[0] - w.f.x, root.shown[1] - w.f.y, Math.max(0, root.shown[2] - root.shown[0]), Math.max(0, root.shown[3] - root.shown[1])); readonly property real corner: Math.max(0, root.shown[4])
                    readonly property real dim: root.job.conf.dim ?? 0.42; property real glow: root.has ? 0 : 0.2; Behavior on glow { NumberAnimation { duration: root.still ? 1 : 200 } }
                    property color line: root.has ? Qt.rgba(1, 1, 1, 0.92) : Qt.alpha(root.acc, 0.85); Behavior on line { ColorAnimation { duration: root.still ? 1 : 160 } } readonly property color light: root.acc
                }
                Repeater { model: root.has && root.set && root.sel.width > 40 && root.sel.height > 40 ? [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]] : []; Rectangle { required property var modelData; x: root.shown[0] - w.f.x + (root.shown[2] - root.shown[0]) * modelData[0] - 4; y: root.shown[1] - w.f.y + (root.shown[3] - root.shown[1]) * modelData[1] - 4; scale: root.still ? 1 : 0; Component.onCompleted: scale = 1; Behavior on scale { NumberAnimation { duration: root.still ? 1 : 180; easing.type: Easing.OutCubic } } width: 8; height: 8; radius: 4; color: "#ffffff"; border { width: 1; color: "#66000000" } } }

                MouseArea {
                    id: m; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property string grip: ""       // edges being pulled: any of l r t b, or "move"
                    property real ax: 0
                    property real ay: 0
                    property rect was
                    property bool moved: false
                    function edge(x: real, y: real): string { if (!root.set) return ""; const s = w.s, n = 9; if (x < s.x - n || x > s.x + s.width + n || y < s.y - n || y > s.y + s.height + n) return ""; let g = ""; if (Math.abs(x - s.x) <= n) g += "l"; else if (Math.abs(x - s.x - s.width) <= n) g += "r"; if (Math.abs(y - s.y) <= n) g += "t"; else if (Math.abs(y - s.y - s.height) <= n) g += "b"; return g || "move"; }
                    cursorShape: { const g = pressed ? grip : edge(mouseX, mouseY); return g === "move" ? Qt.SizeAllCursor : g === "l" || g === "r" ? Qt.SizeHorCursor : g === "t" || g === "b" ? Qt.SizeVerCursor : g === "lt" || g === "rb" ? Qt.SizeFDiagCursor : g === "rt" || g === "lb" ? Qt.SizeBDiagCursor : Qt.CrossCursor; }
                    onPressed: e => { if (e.button === Qt.RightButton) { if (root.has) { root.sel = Qt.rect(0, 0, 0, 0); root.set = false; root.look(0); } else Qt.quit(); return; } ax = e.x + w.f.x; ay = e.y + w.f.y; was = root.sel; moved = false; grip = edge(e.x, e.y); if (!grip) { root.set = false; root.sel = Qt.rect(0, 0, 0, 0); root.look(0); } }
                    onPositionChanged: e => {
                        const x = Math.max(root.all.x, Math.min(root.all.x + root.all.width, Math.round(e.x + w.f.x))), y = Math.max(root.all.y, Math.min(root.all.y + root.all.height, Math.round(e.y + w.f.y))); root.mx = Math.min(x, root.all.x + root.all.width - 1); root.my = Math.min(y, root.all.y + root.all.height - 1);
                        if (!pressed) { root.look(0); return; } if (!(pressedButtons & Qt.LeftButton)) return;
                        if (!moved && Math.abs(x - ax) + Math.abs(y - ay) < 4) return; if (!moved) { moved = true; root.win = null; }
                        if (grip === "move") { root.grab = true; root.sel = root.hold(Qt.rect(was.x + x - ax, was.y + y - ay, was.width, was.height)); return; }
                        let l = ax, t = ay, r = x, b = y; if (grip) { l = grip.includes("l") ? x : was.x; r = grip.includes("r") ? x : was.x + was.width; t = grip.includes("t") ? y : was.y; b = grip.includes("b") ? y : was.y + was.height; } else if (e.modifiers & Qt.ShiftModifier) { const d = Math.max(Math.abs(r - l), Math.abs(b - t)); r = l + Math.sign(r - l || 1) * d; b = t + Math.sign(b - t || 1) * d; }
                        root.sel = Qt.rect(Math.min(l, r), Math.min(t, b), Math.abs(r - l), Math.abs(b - t)); root.grab = true;
                    }
                    onReleased: e => {
                        if (e.button !== Qt.LeftButton) return; root.grab = false; if (moved) { if (root.has) root.let_go(); return; }
                        if (root.what === "color") { root.sel = Qt.rect(root.mx, root.my, 1, 1); root.let_go(); return; } if (grip) return;
                        const c = root.win; root.sel = c ? Qt.rect(Math.max(root.all.x, c.x), Math.max(root.all.y, c.y), Math.min(c.w, root.all.x + root.all.width - Math.max(root.all.x, c.x)), Math.min(c.h, root.all.y + root.all.height - Math.max(root.all.y, c.y))) : Qt.rect(w.f.x, w.f.y, w.f.w, w.f.h); root.let_go();
                    }
                    property real turned: 0
                    onWheel: e => { if (root.set || root.has || root.what === "color") return; turned += e.angleDelta.y; while (Math.abs(turned) >= 120) { const s = Math.sign(turned); turned -= s * 120; root.look(-s); } }
                    onDoubleClicked: root.finish(root.first)
                }
                Keys.onPressed: e => {
                    const k = e.key, big = e.modifiers & Qt.ShiftModifier, ctrl = e.modifiers & Qt.ControlModifier; e.accepted = true;
                    if (k === Qt.Key_Escape) Qt.quit(); else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) root.look(k === Qt.Key_Tab ? 1 : -1); else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (!root.has) { root.sel = Qt.rect(w.f.x, w.f.y, w.f.w, w.f.h); root.set = true; } root.finish(root.first); }
                    else if (ctrl && k === Qt.Key_A) { root.sel = Qt.rect(w.f.x, w.f.y, w.f.w, w.f.h); root.win = null; root.set = true; }
                    else if (!root.has && k === Qt.Key_L && root.job.last) { const l = root.job.last; root.sel = root.hold(Qt.rect(l[0], l[1], l[2], l[3])); root.win = null; root.set = true; }
                    else if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(k) && root.has) { const n = ctrl ? 10 : 1, dx = k === Qt.Key_Left ? -n : k === Qt.Key_Right ? n : 0, dy = k === Qt.Key_Up ? -n : k === Qt.Key_Down ? n : 0, s = root.sel; root.win = null; root.sel = big ? Qt.rect(s.x, s.y, Math.max(1, Math.min(root.all.x + root.all.width - s.x, s.width + dx)), Math.max(1, Math.min(root.all.y + root.all.height - s.y, s.height + dy))) : root.hold(Qt.rect(s.x + dx, s.y + dy, s.width, s.height)); }
                    else if (root.set && root.what === "shot") { if (ctrl && k === Qt.Key_C) root.finish("copy"); else if (ctrl && k === Qt.Key_S) root.finish("save"); else if (k === Qt.Key_E) root.finish("edit"); else if (k === Qt.Key_P) root.finish("pin"); else if (k === Qt.Key_T) root.finish("text"); else if (k === Qt.Key_R) root.finish("record"); else if (k === Qt.Key_G) root.finish("gif"); }
                }
                // What it is, its size and place. It travels with the shape.
                Rectangle { id: tag; readonly property real l: root.shown[0] - w.f.x; readonly property real t: root.shown[1] - w.f.y; readonly property bool above: t > 34; property real wide: sz.implicitWidth + 20; Behavior on wide { enabled: !root.still && !root.grab; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    visible: root.what !== "color" && (root.has || w.here) && l < scene.width && root.shown[2] - w.f.x > 0; x: Math.max(6, Math.min(scene.width - width - 6, l)); y: Math.max(7, above ? t - 32 : t + 8); width: wide; height: 25; radius: 8; color: "#ec0e1114"; border { width: 1; color: O.ink_(0.1) } clip: true
                    Row { id: sz; x: 10; height: parent.height; spacing: 8
                        L { visible: !root.has; anchors.verticalCenter: parent.verticalCenter; size: 13; name: root.about[0]; color: root.acc }
                        T { visible: !root.has; height: parent.height; verticalAlignment: Text.AlignVCenter; font.pixelSize: 12; color: O.ink; text: root.about[1] }
                        T { visible: !root.has && text !== ""; height: parent.height; width: Math.min(implicitWidth, 260); elide: Text.ElideRight; textFormat: Text.PlainText; verticalAlignment: Text.AlignVCenter; font.pixelSize: 12; color: O.dim; text: root.about[2] }
                        N { height: parent.height; color: root.has ? O.ink : O.faint; text: Math.round((root.goal[2] - root.goal[0]) * w.f.scale) + " × " + Math.round((root.goal[3] - root.goal[1]) * w.f.scale) }
                        N { visible: root.has; height: parent.height; color: O.faint; text: root.sel.x + ", " + root.sel.y } } }
                // Pixels under the pointer
                Rectangle { id: lens; visible: w.here && !(root.set && !m.pressed) && (root.what === "color" || (root.job.conf.magnifier ?? true)); readonly property int n: 17; readonly property real px: root.mx - w.f.x; readonly property real py: root.my - w.f.y; readonly property bool toRight: px + 24 + width < scene.width; readonly property bool below: py + 24 + height < scene.height
                    x: toRight ? px + 22 : px - width - 22; y: below ? py + 22 : py - height - 22; width: 138; height: 138 + 24; radius: 6; color: "#f20e1114"; border { width: 1; color: O.ink_(0.2) }
                    ShaderEffectSource { x: 1; y: 1; width: 136; height: 136; sourceItem: shot; smooth: false; live: true; recursive: false; sourceRect: Qt.rect(Math.floor(lens.px) - 8, Math.floor(lens.py) - 8, 17, 17); textureSize: Qt.size(Math.round(17 * w.f.scale), Math.round(17 * w.f.scale)) }
                    Rectangle { x: 1 + 64; y: 1 + 64; width: 8; height: 8; color: "transparent"; border { width: 1; color: "#ffffff" } Rectangle { anchors { fill: parent; margins: -1 } color: "transparent"; border { width: 1; color: "#99000000" } } }
                    Rectangle { visible: root.what === "color"; x: 9; y: 144; width: 11; height: 11; radius: 3; color: pix.hex || "transparent"; border { width: 1; color: O.ink_(0.3) } }
                    N { x: root.what === "color" ? 26 : 9; y: 138; width: 120; height: 23; color: O.ink; text: root.what === "color" ? pix.hex : root.mx + ", " + root.my }
                    Canvas { id: pix; property string hex: ""; readonly property string src: root.what === "color" ? O.url(w.f.file) : ""; width: 1; height: 1; opacity: 0.01; renderStrategy: Canvas.Immediate; onSrcChanged: if (src) loadImage(src); onImageLoaded: requestPaint(); readonly property int at: Math.floor(lens.px) * 100000 + Math.floor(lens.py); onAtChanged: if (src && lens.visible) requestPaint()
                        onPaint: { if (!isImageLoaded(src)) return; const c = getContext("2d"), k = w.f.scale; c.drawImage(src, -Math.floor(lens.px * k), -Math.floor(lens.py * k)); const d = c.getImageData(0, 0, 1, 1).data; hex = "#" + [d[0], d[1], d[2]].map(v => v.toString(16).padStart(2, "0")).join(""); } } }
                // What to do with it
                Rectangle { id: bar; visible: root.set && root.has && !root.gone && root.sel.x + root.sel.width / 2 >= w.f.x && root.sel.x + root.sel.width / 2 < w.f.x + w.f.w; readonly property bool below: w.s.y + w.s.height + 58 < scene.height; readonly property bool above: w.s.y > 90
                    x: Math.max(8, Math.min(scene.width - width - 8, w.s.x + w.s.width / 2 - width / 2)); y: below ? w.s.y + w.s.height + 12 : above ? w.s.y - 82 : w.s.y + w.s.height - 58; width: acts.width + 12; height: 46; radius: 23; color: "#f412161a"; border { width: 1; color: O.ink_(0.12) }
                    MouseArea { anchors.fill: parent; hoverEnabled: true } property real come: visible ? 1 : 0; opacity: come; transform: Translate { y: (1 - bar.come) * (bar.below ? -8 : 8) } Behavior on come { enabled: bar.visible && !root.still; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    Row { id: acts; x: 6; y: 6; spacing: 3; Repeater { model: root.actions; Btn { required property var modelData; required property int index; icon: modelData[1]; text: index === 0 || modelData[0] === root.first ? modelData[2] : ""; strong: modelData[0] === root.first; bare: true; tall: 34; tip: text ? "" : modelData[2]; keys: modelData[3]; onClicked: root.finish(modelData[0]) } } Rectangle { width: 1; height: 20; y: 7; color: O.ink_(0.14) } Btn { icon: "x"; bare: true; tall: 34; tip: "Cancel"; keys: "Esc"; onClicked: Qt.quit() } } }
                Rectangle { visible: !root.has && w.here && !m.pressed && opacity > 0.01; opacity: root.my - w.f.y > scene.height - 170 ? 0 : 1; Behavior on opacity { NumberAnimation { duration: root.still ? 1 : 160 } } anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 28 } width: hint.implicitWidth + 32; height: 32; radius: 16; color: "#d90e1114"; T { id: hint; anchors.centerIn: parent; font.pixelSize: 12; color: O.dim; text: root.what === "color" ? "Click a pixel to copy its colour. Esc cancels" : root.what === "text" ? "Drag over text or a code. Esc cancels" : "Drag an area or click what is lit. Scroll to go further in or out. Enter takes the whole screen" + (root.job.last ? ". L repeats the last area" : "") } }
            }
        }
    }
}
