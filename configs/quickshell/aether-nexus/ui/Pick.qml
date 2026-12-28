import QtQuick
import qs.core
import qs.components
// One of a few
Rectangle {
    id: root
    property var options: [] // [value, label]
    property string path: ""
    property var value: path ? N.at(path) : undefined
    signal picked(var v)
    implicitWidth: row.width + 6; implicitHeight: 32; radius: 7; color: C.ink_(0.06)
    Row { id: row; x: 3; y: 3; Repeater { model: root.options; Rectangle { id: o; required property var modelData; readonly property bool on: root.value === modelData[0]; width: t.implicitWidth + 22; height: 26; radius: 8; color: on ? C.ink_(0.92) : m.containsMouse ? C.ink_(0.1) : "transparent"; Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
        T { id: t; anchors.centerIn: parent; text: o.modelData[1]; color: o.on ? C.night : C.dim; font { pixelSize: 12; weight: Font.Medium } } MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.path) N.set(root.path, o.modelData[0]); root.picked(o.modelData[0]); } } } } }
}
