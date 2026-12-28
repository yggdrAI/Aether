import QtQuick
import qs.components

// A button with words
Rectangle {
    id: root
    property string text
    property bool strong: false
    signal clicked()
    implicitWidth: Math.min(170, label.implicitWidth + 28); implicitHeight: 32; radius: 16
    color: strong ? Tint.w(m.pressed ? 0.75 : m.containsMouse ? 1 : 0.92) : Tint.w(m.pressed ? 0.24 : m.containsMouse ? 0.17 : 0.1)
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Words { id: label; anchors { fill: parent; leftMargin: 14; rightMargin: 14 } horizontalAlignment: Text.AlignHCenter; text: root.text; font.pixelSize: 12; color: root.strong ? "#0a0a0b" : Tint.w(0.95) }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
