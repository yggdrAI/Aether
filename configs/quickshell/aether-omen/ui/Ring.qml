import QtQuick
import QtQuick.Shapes
Item {
    id: root
    property real value: 0
    property color color: O.acc
    property real thick: 6
    property real gap: 80 // degrees left open at the bottom
    property real from: 90 + gap / 2
    readonly property real shown: gl.value
    property Glide gl: Glide { to: Math.max(0, Math.min(1, root.value)); least: 0.03 }
    property color back: O.ink_(0.08)
    readonly property real r: Math.min(width, height) / 2 - thick / 2
    Shape {
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: root.back; strokeWidth: root.thick; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r; radiusY: root.r; startAngle: root.from; sweepAngle: 360 - root.gap } }
        ShapePath { strokeColor: root.shown > 0.004 ? root.color : "transparent"; strokeWidth: root.thick; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r; radiusY: root.r; startAngle: root.from; sweepAngle: (360 - root.gap) * root.shown } }
    }
}
