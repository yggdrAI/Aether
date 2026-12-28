import QtQuick
import qs.components

// Icon button
Rectangle {
    id: root
    property string icon
    property real size: 15
    property color tint: Theme.textMuted
    property string label // for screen readers
    signal clicked()
    width: 26; height: 26; radius: 8
    color: tap.pressed ? Theme.surfaceActive : tap.containsMouse && enabled ? Theme.surfaceHover : "transparent"
    opacity: enabled ? 1 : 0.35
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button; Accessible.name: label
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Ring {}
    Lucide { anchors.centerIn: parent; size: root.size; name: root.icon; color: root.tint; soft: true }
    MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
