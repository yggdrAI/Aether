import QtQuick
import Quickshell
import qs.components
import qs.services

// One window in the switcher or the overview: preview, and below it icon, title and where it is
Item {
    id: root
    required property var toplevel
    property bool selected: false
    property bool running: true
    property real dress: 1       // everything around the preview; fades while it flies
    property bool there: true    // show the workspace also if it is the current one
    readonly property bool hovered: over.hovered
    readonly property bool minimised: Tasks.minimised(toplevel)
    readonly property real foot: 32
    signal chosen()
    signal pointed()             // the pointer moved here itself; it was not the tile that came to the pointer
    signal menu(x: real, y: real)

    Rectangle {
        anchors { fill: face; margins: -5 }
        radius: 15; color: "transparent"; opacity: root.dress
        border { width: 2; color: root.selected ? Theme.accent : root.hovered ? Theme.borderBright : "transparent" }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    }
    Preview {
        id: face
        width: parent.width; height: parent.height
        toplevel: root.toplevel; running: root.running; eager: root.running && (root.selected || root.hovered)
        opacity: root.minimised ? 0.6 : 1
    }
    HoverHandler { id: over }
    MouseArea {
        anchors.fill: face; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        property point was: Qt.point(-1, -1)
        onPositionChanged: e => { const p = mapToItem(null, e.x, e.y); if (was.x >= 0 && Math.abs(p.x - was.x) + Math.abs(p.y - was.y) > 3) root.pointed(); if (was.x < 0) was = p; }
        onExited: was = Qt.point(-1, -1)
        onClicked: e => { if (e.button === Qt.RightButton) root.menu(e.x, e.y); else if (e.button === Qt.MiddleButton) Tasks.shut(root.toplevel); else root.chosen(); }
    }
    Rectangle { // close, only while the pointer is here
        anchors { right: parent.right; top: parent.top; margins: 6 }
        width: 26; height: 26; radius: 13; opacity: root.hovered ? root.dress : 0; visible: opacity > 0.01
        color: x.containsMouse ? Theme.red : Qt.rgba(0, 0, 0, 0.62)
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Icon { anchors.centerIn: parent; name: "close"; size: 15; color: "#ffffff" }
        MouseArea { id: x; anchors.fill: parent; hoverEnabled: true; onClicked: Tasks.shut(root.toplevel) }
    }
    Row {
        y: root.height + 8; height: 20; spacing: 6; opacity: root.dress
        anchors.horizontalCenter: parent.horizontalCenter
        AppIcon { id: icon; anchors.verticalCenter: parent.verticalCenter; implicitSize: 16; icon: Tasks.entry(root.toplevel)?.icon ?? root.toplevel?.wayland?.appId ?? "" }
        Label { height: 20; width: Math.min(implicitWidth, root.width - 22 - (tag.visible ? tag.width + 6 : 0)); text: root.toplevel?.title || Tasks.entry(root.toplevel)?.name || ""; font.pixelSize: 12; textFormat: Text.PlainText; color: root.selected ? Theme.text : Theme.textMuted }
        Rectangle {
            id: tag
            visible: root.there || root.minimised
            width: inside.width + 12; height: 18; radius: 9; color: Theme.surfaceActive; anchors.verticalCenter: parent.verticalCenter
            Row { id: inside; anchors.centerIn: parent; spacing: 3
                Icon { visible: root.minimised; name: "minimize"; size: 12; height: 18; color: Theme.textMuted }
                Label { height: 18; text: Tasks.place(root.toplevel); font.pixelSize: 10; color: Theme.textMuted }
            }
        }
    }
}
