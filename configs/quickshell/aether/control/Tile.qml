import QtQuick
import qs.components

// Quick setting: icon side toggles, the rest expands when there is more to show
Rectangle {
    id: root
    property string icon
    property string title
    property string detail
    property bool on: false
    property color tint: Theme.accent
    property bool expandable: false
    property bool expanded: false
    signal toggled()
    signal expand()
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: expandable ? expand() : toggled()
    opacity: enabled ? 1 : 0.45
    Ring {}
    implicitHeight: 58
    radius: 18
    color: expanded ? Theme.surfaceActive : mouse.containsMouse ? Theme.surfaceHover : Theme.surface
    border { width: 1; color: on ? Theme.borderBright : Theme.border }
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.expandable ? root.expand() : root.toggled() }
    Rectangle {
        x: 10; y: 10; width: 38; height: 38; radius: 19
        color: root.on ? root.tint : Theme.surfaceHover
        scale: knob.pressed ? 0.9 : 1
        Behavior on color { ColorAnimation { duration: Theme.normal } }
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
        Icon { anchors.centerIn: parent; name: root.icon; size: 19; fill: root.on ? 1 : 0; color: root.on ? Theme.accentInk : Theme.textMuted }
        MouseArea { id: knob; anchors.fill: parent; onClicked: root.toggled() }
    }
    Column {
        x: 58; anchors.verticalCenter: parent.verticalCenter; spacing: 1
        width: parent.width - 58 - (root.expandable ? 26 : 8)
        Label { width: parent.width; text: root.title; font { pixelSize: 12; weight: Font.DemiBold } }
        Label { width: parent.width; text: root.detail; font.pixelSize: 11; color: Theme.textMuted }
    }
    Icon { visible: root.expandable; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } name: "chevron_right"; size: 16; color: Theme.textFaint; rotation: root.expanded ? 90 : 0; Behavior on rotation { NumberAnimation { duration: Theme.normal } } }
}
