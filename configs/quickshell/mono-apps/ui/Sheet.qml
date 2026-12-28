import QtQuick
import qs.components

// Panel laid over the page. Escape or a click outside closes it.
Item {
    id: root
    property bool open: false
    property real wide: 640
    property real high: 560
    default property alias content: inner.data
    signal dismissed()
    anchors.fill: parent; visible: shade.opacity > 0.01
    onOpenChanged: if (open) box.forceActiveFocus()
    Rectangle { id: shade; anchors.fill: parent; color: Qt.rgba(0, 0, 0, Theme.light ? 0.22 : 0.42); opacity: root.open ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } } }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: root.dismissed(); onWheel: e => e.accepted = true }
    Rectangle {
        id: box
        anchors.centerIn: parent; width: Math.min(root.wide, parent.width - 48); height: Math.min(root.high, parent.height - 48); radius: Theme.radiusLarge
        color: Qt.rgba(Theme.glass.r, Theme.glass.g, Theme.glass.b, 1); border { width: 1; color: Theme.borderBright }
        opacity: root.open ? 1 : 0; scale: root.open ? 1 : 0.965
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Keys.onEscapePressed: root.dismissed()
        MouseArea { anchors.fill: parent }
        Item { id: inner; anchors { fill: parent; margins: 22 } }
    }
}
