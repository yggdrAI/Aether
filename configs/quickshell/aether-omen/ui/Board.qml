import QtQuick
import qs.core
// The laptop in three dimensions, drawn by the graphics chip from the readings: height and light are load, colour is
// heat, the fans turn as fast as the sensors say. The arrangement is a drawing, not a measured plan.
Item {
    id: root
    property string view: "all"
    property real holo: 0          // 0 glass, 1 light
    property real lift: 0          // parts apart
    property bool turn: false      // all the way round instead of a slow sway
    property bool drag: false
    property bool pick: false
    property bool beam: false      // a reading beam crosses the board
    property bool dimmed: false    // only the chosen part in full light
    property bool cores: false
    property bool plan: false      // straight from above, nothing turns
    property bool quiet: false
    property string sel: ""
    property real shiftX: 0        // the scene off the middle, in half heights
    property real shiftY: 0
    property real yaw: 0
    property real pitch: 0
    property real zoom: 1
    property string over: ""
    signal chosen(string part)
    readonly property var views: ({ all: [0, 0, 0.06, 5.0, 0.34, 0.74], cpu: [-0.78, 0.05, -0.28, 2.1, 0.5, 0.72], gpu: [0.72, 0.05, -0.3, 2.2, -0.45, 0.7], memory: [-0.1, 0.03, 0.55, 2.0, 0.42, 0.66], storage: [1.05, 0.03, 0.6, 1.6, -0.5, 0.62], cooling: [0, 0, -0.42, 4.1, 0, 0.62], power: [-1.4, 0.03, 0.62, 1.8, 0.5, 0.7] })
    readonly property var spots: ({ cpu: [-0.78, 0.16, -0.3, 0.5, 0.44, 1], gpu: [0.72, 0.18, -0.3, 0.54, 0.48, 2], memory: [-0.1, 0.1, 0.55, 0.6, 0.23, 3], storage: [1.05, 0.1, 0.6, 0.44, 0.14, 4], battery: [-1.4, 0.1, 0.62, 0.52, 0.33, 5], fan1: [-1.69, 0.1, -0.42, 0.37, 0.37, 6], fan2: [1.69, 0.1, -0.42, 0.37, 0.37, 7] })
    readonly property bool runs: visible && D.alive && !plan
    readonly property real aspect: Math.max(0.2, width / Math.max(1, height))
    property var pose: Cam.pose ?? [0, 0, 0.06, 6.4, -0.5, 1.1]
    property int beat: 0
    readonly property real focal: 3.4
    function to_(): var { const v = views[view] ?? views.all, wide = view === "all" || view === "cooling" ? Math.max(1, 1.95 / aspect) : Math.max(1, 1.25 / aspect), t = Cam.clock; if (plan) return [v[0], 0, v[2], v[3] * wide / zoom, 0, 1.5];
        return [v[0], v[1], v[2], v[3] * wide / zoom, (turn ? t * 0.07 : v[4] + 0.09 * Math.sin(t * 0.21)) + yaw + mx * 0.1, Math.max(0.3, Math.min(1.5, v[5] + 0.025 * Math.sin(t * 0.17) + pitch + my * 0.05))]; }
    property real mx: 0
    property real my: 0
    function heat01(t: var, lim: real): real { return t === null || t === undefined ? 0 : Math.max(0, Math.min(1, (t - 25) / (lim - 25))); }
    function goal(): var { const th = D.cpu.threads ?? [], he = D.cpu.heat ?? [], l = [], h = []; for (let i = 0; i < 8; i++) { l.push(Math.max(th[i * 2] ?? 0, th[i * 2 + 1] ?? 0) / 100); h.push(heat01(he[i] ?? D.cpu.temp, D.conf.cpuMax ?? 98)); }
        return [...l, ...h, (D.nv.util ?? 0) / 100, heat01(D.nv.temp, D.conf.nvMax ?? 85), (D.nv.used ?? 0) / (D.nv.total || 1), D.nv.state === "active" ? 1 : 0.12, (D.amd.util ?? 0) / 100, (D.mem.util ?? 0) / 100, Math.min(1, (D.disk.busy ?? 0) / 100), (D.bat.percent ?? 0) / 100, (D.fans[0] ?? 0) / 6000, (D.fans[1] ?? 0) / 6000, Math.min(1, Math.log10(1 + ((D.net.down ?? 0) + (D.net.up ?? 0)) / 20000) / 3)]; }
    function step(dt: real): void {
        if (width < 40 || height < 40 || !visible || !D.live) return;
        const first = Cam.eased === null, g = goal(), k = first || dt <= 0 ? 1 : 1 - Math.exp(-dt * 3.2), e = first ? g : Cam.eased.map((v, i) => v + (g[i] - v) * k); Cam.eased = e; Cam.clock += dt;
        const c = dt <= 0 ? 1 : 1 - Math.exp(-dt * (view === "all" ? 2.4 : 2.8)), t = to_(); let p = pose; if (turn) { const d = Math.round((t[4] - p[4]) / 6.28319) * 6.28319; p = [p[0], p[1], p[2], p[3], p[4] + d, p[5]]; } else { const d = Math.round((p[4] - t[4]) / 6.28319) * 6.28319; p = [p[0], p[1], p[2], p[3], p[4] - d, p[5]]; }
        const q = held ? 1 : c; pose = p.map((v, i) => v + (t[i] - v) * (i > 3 ? q : c)); if (!pose.every(Number.isFinite)) pose = t; Cam.pose = pose; Cam.holo += (holo - Cam.holo) * c; Cam.lift += (lift - Cam.lift) * c;
        const s = effect; s.loadA = Qt.vector4d(e[0], e[1], e[2], e[3]); s.loadB = Qt.vector4d(e[4], e[5], e[6], e[7]); s.heatA = Qt.vector4d(e[8], e[9], e[10], e[11]); s.heatB = Qt.vector4d(e[12], e[13], e[14], e[15]); s.gpu = Qt.vector4d(e[16], e[17], e[18], e[19]); s.rest = Qt.vector4d(e[20], e[21], e[22], e[23]);
        a1 = (a1 + dt * e[24] * 11) % 6.28319; a2 = (a2 + dt * e[25] * 11) % 6.28319; s.fan = Qt.vector4d(a1, a2, e[24], e[25]); s.time = Cam.clock;
        if (beam) run = run > 2.5 || run < -5 ? -2.5 : run + dt * 1.1; else run = run > -9 && run < 2.5 ? run + dt * 1.6 : -10;
        s.holo = Cam.holo < 0.01 ? 0 : Cam.holo > 0.985 ? 1 : Cam.holo; s.fx = Qt.vector4d(e[26], run, dimmed || sel !== "" ? spots[sel || ({ cpu: "cpu", gpu: "gpu", memory: "memory", storage: "storage", power: "battery", cooling: "fan1" })[view]]?.[5] ?? 0 : 0, Cam.lift);
        s.cam = Qt.vector4d(pose[4], pose[5], pose[3], focal); s.look = Qt.vector4d(pose[0], pose[1], pose[2], aspect); beat++; }
    property bool held: false
    property real a1: 0
    property real a2: 0
    property real run: -10
    // From the scene to the picture, for labels
    function at(x: real, y: real, z: real): point { beat; const [lx, ly, lz, d, yw, pt] = pose, cp = Math.cos(pt), dx = cp * Math.sin(yw), dy = Math.sin(pt), dz = cp * Math.cos(yw), vx = x - lx - dx * d, vy = y - ly - dy * d, vz = z - lz - dz * d, w = -(vx * dx + vy * dy + vz * dz), rx = Math.cos(yw), rz = -Math.sin(yw), ux = -dy * Math.sin(yw), uy = cp, uz = -dy * Math.cos(yw); return Qt.point(root.width * 0.5 + (vx * rx + vz * rz) / w * focal * root.height / 2 + shiftX * root.height / 2, root.height * 0.5 - (vx * ux + vy * uy + vz * uz) / w * focal * root.height / 2 + shiftY * root.height / 2); }
    function hit(px: real, py: real): string { const [lx, ly, lz, d, yw, pt] = pose, cp = Math.cos(pt), dx = cp * Math.sin(yw), dy = Math.sin(pt), dz = cp * Math.cos(yw), u = ((px - width / 2) / (height / 2) - shiftX) / focal, v = -((py - height / 2) / (height / 2) - shiftY) / focal, rx = -dx + Math.cos(yw) * u - dy * Math.sin(yw) * v, ry = -dy + cp * v, rz = -dz - Math.sin(yw) * u - dy * Math.cos(yw) * v, h = 0.08 + Cam.lift * 0.3, t = (h - ly - dy * d) / ry; if (!(t > 0)) return ""; const x = lx + dx * d + rx * t, z = lz + dz * d + rz * t; for (const k in spots) { const s = spots[k]; if (Math.abs(x - s[0]) < s[3] && Math.abs(z - s[2]) < s[4]) return k; } return ""; }
    Timer { running: root.runs; repeat: true; property real was: 0; interval: !D.front ? 100 : !(D.bat.plugged ?? true) || D.motion < 0.6 || root.quiet ? 50 : D.motion > 1.4 ? 16 : 33; onRunningChanged: was = 0; onTriggered: { const n = Date.now(), dt = was ? Math.min(0.12, (n - was) / 1000) : 0.03; was = n; root.step(dt); } }
    onVisibleChanged: if (visible && !runs) step(0)
    Connections { target: D; enabled: !root.runs && root.visible; function onRevChanged() { root.step(0); } }
    onViewChanged: if (!runs) step(0)
    onPlanChanged: if (!runs) step(0)
    onSelChanged: if (!runs) step(0)
    onZoomChanged: if (!runs) step(0)
    onWidthChanged: if (!runs) step(0)
    onHeightChanged: if (!runs) step(0)
    onLiftChanged: if (!runs) step(0)
    onHoloChanged: if (!runs) step(0)
    Component.onCompleted: step(runs ? 0.001 : 0)
    Item { anchors.fill: parent; clip: root.shiftX !== 0 || root.shiftY !== 0
        ShaderEffect {
            id: effect
            x: root.shiftX * root.height / 2; y: root.shiftY * root.height / 2; width: root.width; height: root.height; blending: true
            // Drawn larger and scaled down: finer edges
            layer { enabled: true; smooth: true; textureSize: Qt.size(Math.round(width * 1.5), Math.round(height * 1.5)) }
            property real time: 0; property real holo: 1; property real fine: D.conf.holoDetail ?? true ? 1 : 0
            property vector4d cam: Qt.vector4d(0.4, 0.7, 5, 3.4); property vector4d look: Qt.vector4d(0, 0, 0, 2)
            property vector4d loadA; property vector4d loadB; property vector4d heatA; property vector4d heatB; property vector4d gpu; property vector4d rest; property vector4d fan
            property vector4d soft: root.view === "all" ? Qt.vector4d(0.06, 0.06, 0.08, 0.16) : Qt.vector4d(0.34, 0.12, 0.16, 0.3)
            property vector4d fx: Qt.vector4d(0, -10, 0, 0); property vector4d tint: Qt.vector4d(O.glow.r * O.glow.r, O.glow.g * O.glow.g, O.glow.b * O.glow.b, 1)
            fragmentShader: "../fx/board.frag.qsb"
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; enabled: root.pick || root.drag; hoverEnabled: true; cursorShape: root.over !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor; property real lx; property real ly; property bool moved
        onPressed: e => { lx = e.x; ly = e.y; moved = false; }
        onPositionChanged: e => { if (pressed && root.drag) { if (Math.abs(e.x - lx) + Math.abs(e.y - ly) > 2) moved = true; root.held = true; root.yaw -= (e.x - lx) * 0.006; root.pitch = Math.max(-0.6, Math.min(0.75, root.pitch + (e.y - ly) * 0.004)); lx = e.x; ly = e.y; if (!root.runs) root.step(0); } else { root.over = root.pick ? root.hit(e.x, e.y) : ""; if (!root.drag) { root.mx = -(e.x / width * 2 - 1); root.my = e.y / height * 2 - 1; } } }
        onReleased: { root.held = false; if (!moved && root.pick) root.chosen(root.hit(lx, ly)); }
        onExited: { root.over = ""; root.mx = 0; root.my = 0; }
        onWheel: e => { if (root.drag) root.zoom = Math.max(0.6, Math.min(3.2, root.zoom * (e.angleDelta.y > 0 ? 1.12 : 0.89))); else e.accepted = false; }
        onDoubleClicked: if (root.drag) { root.yaw = 0; root.pitch = 0; root.zoom = 1; } }
    // Clock over every core
    Repeater { model: root.cores ? 8 : 0; T { required property int index; readonly property point p: root.at(-0.78 + ((index % 4) - 1.5) * 0.215, 0.1 + 0.11 * (Cam.eased?.[index] ?? 0) + Cam.lift * 0.53, -0.3 + (Math.floor(index / 4) - 0.5) * 0.27 - 0.11); x: p.x - width / 2; y: p.y - height / 2; text: O.n(Math.max(D.cpu.freq?.[index * 2] ?? 0, D.cpu.freq?.[index * 2 + 1] ?? 0) / 1000, 1); color: O.ink; style: Text.Outline; styleColor: Qt.rgba(0.03, 0.04, 0.06, 0.4); font { pixelSize: Math.max(10, root.height * 0.042); weight: Font.Medium } } }
}
