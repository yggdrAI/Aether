import QtQuick
import qs.components
// One of a few, as words; the chosen one is lit
Row {
    id: root
    property var options: []
    property var value
    property int size: 14
    signal picked(var v)
    spacing: 18; height: 30
    Repeater { model: root.options; T { required property var modelData; readonly property bool on: root.value === modelData[0]; height: root.height; text: modelData[1]; color: on ? O.ink : m.containsMouse ? O.dim : O.faint; font { pixelSize: root.size; weight: on ? Font.DemiBold : Font.Medium } Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
        Rectangle { y: parent.height - 3; height: 2; radius: 1; color: O.ink; width: parent.on ? parent.width : 0; opacity: parent.on ? 1 : 0; Behavior on width { NumberAnimation { duration: Theme.ms(220); easing.type: Easing.OutCubic } } }
        MouseArea { id: m; anchors { fill: parent; margins: -4 } hoverEnabled: true; onClicked: root.picked(parent.modelData[0]) } } }
}
