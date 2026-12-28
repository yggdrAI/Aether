import QtQuick
import QtQuick.Shapes
import qs.core
// The last minute of all sixteen threads as ridges, one behind the other
Item {
    id: root
    readonly property int count: D.caps.cores?.length ?? 16
    property var rows: []
    function load(): void { if (!visible || width < 10) return; const t = D.live?.t ?? 0, n = count, o = []; for (let i = n - 1; i >= 0; i--) { const z = i / Math.max(1, n - 1), k = 1 - 0.42 * z, w = width * k, x0 = (width - w) / 2, y0 = height - 4 - (height - 62) * (1 - Math.pow(1 - z, 1.5)), hh = 64 * k, pts = D.series("c" + i, 62).filter(p => p[1] !== null).map(p => [Math.max(0, 1 - (t - p[0]) / 60), p[1] / 100]); if (pts.length < 2) continue; const line = [Qt.point(x0, y0)]; let was = pts[0]; for (const p of pts) line.push(Qt.point(x0 + p[0] * w, y0 - hh * (p[1] * 0.7 + was[1] * 0.3))), was = p; line.push(Qt.point(x0 + w, y0)); o.push({ line, z }); } rows = o; }
    Connections { target: D; function onRevChanged() { root.load(); } }
    onWidthChanged: load()
    onVisibleChanged: load()
    Component.onCompleted: load()
    Repeater { model: root.rows.length; Shape { id: s; required property int index; readonly property var r: root.rows[index] ?? null; readonly property real near: 1 - (r?.z ?? 0); anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: Qt.alpha(O.acc, 0.12 + 0.75 * s.near * s.near); strokeWidth: 0.9 + 0.6 * s.near; joinStyle: ShapePath.RoundJoin; fillGradient: LinearGradient { x1: 0; y1: 0; x2: 0; y2: root.height; GradientStop { position: 0; color: "#101318" } GradientStop { position: 1; color: "#0b0d10" } } PathPolyline { path: s.r?.line ?? [] } } } }
}
