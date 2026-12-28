import QtQuick
import QtQuick.Shapes
// A small line of plain values, oldest first
Item {
    id: root
    property var values: []
    property real to: 0
    property color color: O.acc
    readonly property real peak: to || Math.max(1e-6, values.reduce((m, v) => v !== null && v > m ? v : m, 0)) * 1.1
    readonly property var line: { const n = values.length; if (n < 2 || width < 2) return []; const o = []; let run = []; values.forEach((v, i) => { if (v === null) { if (run.length > 1) o.push(run); run = []; } else run.push(Qt.point(i / (n - 1) * width, height - 1 - Math.min(1, v / peak) * (height - 2))); }); if (run.length > 1) o.push(run); return o; }
    Rectangle { y: parent.height; width: parent.width; height: 1; color: O.ink_(0.1) }
    Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: -1; fillColor: Qt.alpha(root.color, 0.1); PathMultiline { paths: root.line.map(r => [Qt.point(r[0].x, root.height), ...r, Qt.point(r[r.length - 1].x, root.height)]) } }
        ShapePath { strokeColor: root.color; strokeWidth: 1.3; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathMultiline { paths: root.line } } }
}
