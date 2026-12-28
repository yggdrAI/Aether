import QtQuick
import qs.components
// One of a few
Rectangle {
    id: root
    property var options: [] // [value, label]
    property var value
    signal picked(var v)
    implicitWidth: row.width + 6; implicitHeight: 30; radius: 15; color: O.ink_(0.05)
    Row { id: row; x: 3; y: 3; Repeater { model: root.options; Rectangle { id: o; required property var modelData; readonly property bool on: root.value === modelData[0]; width: t.implicitWidth + 20; height: 24; radius: 12; color: on ? O.ink_(0.9) : m.containsMouse ? O.ink_(0.09) : "transparent"; Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
        T { id: t; anchors.centerIn: parent; text: o.modelData[1]; color: o.on ? O.black : O.dim; font { pixelSize: 12; weight: Font.DemiBold } } MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.picked(o.modelData[0]) } } } }
}
