import QtQuick
import QtQuick.Shapes
import qs.components

// A small ring with one number
Rectangle {
    id: root
    property string title
    property var value: null    // 0 to 100, or null when there is nothing to show
    property string below
    property string off: "–"
    implicitHeight: 92; radius: Theme.radius; color: Theme.surface; border { width: 1; color: Theme.border }
    property real shown: value ?? 0
    Behavior on shown { NumberAnimation { duration: Theme.ms(600); easing.type: Easing.OutCubic } }
    readonly property color tone: shown > 92 ? Theme.red : Theme.accent
    Shape {
        id: ring
        anchors.horizontalCenter: parent.horizontalCenter; y: 9; width: 48; height: 48; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: 4; strokeColor: Theme.ink(0.12); fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 24; centerY: 24; radiusX: 21; radiusY: 21; startAngle: 135; sweepAngle: 270 } }
        ShapePath { strokeWidth: root.value === null ? 0 : 4; strokeColor: root.value === null ? "transparent" : root.tone; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 24; centerY: 24; radiusX: 21; radiusY: 21; startAngle: 135; sweepAngle: Math.max(0.1, 270 * Math.min(1, root.shown / 100)) } }
    }
    Label { anchors.centerIn: ring; text: root.value === null ? root.off : Math.round(root.shown); font { pixelSize: root.value === null && root.off.length > 2 ? 10 : 15; weight: Font.DemiBold } color: root.value === null ? Theme.textFaint : Theme.text }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 54; text: root.title; font { pixelSize: 11; weight: Font.DemiBold } }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 70; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: root.below; font.pixelSize: 10; color: Theme.textMuted }
}
