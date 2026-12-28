import QtQuick
import qs.components

// A round button: only its icon, and a faint disc under the pointer
Rectangle {
    id: root
    property string icon
    property real size: 18
    property color ink: Tint.w(0.95)
    property bool plain: true
    signal clicked()
    width: 40; height: 40; radius: height / 2
    opacity: enabled ? 1 : 0.28
    color: Tint.w(m.pressed ? 0.2 : m.containsMouse ? 0.13 : plain ? 0 : 0.08)
    scale: m.pressed ? 0.93 : 1
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Behavior on scale { NumberAnimation { duration: Theme.fast } }
    Glyph { anchors.centerIn: parent; name: root.icon; size: root.size; color: root.ink }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
