import QtQuick
import QtQuick.Shapes
import qs.core
// Turns only when the sensor says that the fan turns, faster with more revolutions
Item {
    id: root
    Spin { on: (root.rpm ?? 0) > 0 }
    property var rpm: null
    property real turn: 0
    property real last: 0
    Connections { target: D; enabled: root.visible && (root.rpm ?? 0) > 0; function onClockChanged() { root.turn = (root.turn + (D.clock - root.last) * root.rpm / 14) % 360; root.last = D.clock; } }
    onRpmChanged: last = D.clock
    Rectangle { anchors.fill: parent; radius: width / 2; color: "#0e1013"; border { width: 1; color: O.ink_(0.14) } }
    Item { anchors { fill: parent; margins: 5 } rotation: root.turn
        Repeater { model: 9; Shape { id: b; required property int index; anchors.fill: parent; rotation: index * 40; preferredRendererType: Shape.CurveRenderer; readonly property real r: width / 2
            ShapePath { strokeWidth: -1; fillColor: O.ink_((root.rpm ?? 0) > 0 ? 0.42 : 0.2); startX: b.r; startY: b.r * 0.72; PathQuad { x: b.r * 1.36; y: b.r * 0.1; controlX: b.r * 0.98; controlY: b.r * 0.3 } PathQuad { x: b.r * 1.16; y: b.r * 0.8; controlX: b.r * 1.32; controlY: b.r * 0.5 } PathLine { x: b.r; y: b.r * 0.72 } } } } }
    Rectangle { anchors.centerIn: parent; width: parent.width * 0.3; height: width; radius: width / 2; color: "#1d2025"; border { width: 1; color: O.ink_(0.16) } }
}
