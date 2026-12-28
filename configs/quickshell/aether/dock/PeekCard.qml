import QtQuick
import qs.components
import qs.services
import qs.tasks

// One window in the dock's preview: its picture, and beneath it only its icon and title.
Item {
    id: root
    required property var toplevel // a HyprlandToplevel
    property real shape: 1.6
    property real tall: 200        // height of the picture row
    property bool running: true    // aether-captured only while on screen
    readonly property bool hovered: over.hovered
    signal chosen()
    signal menu(x: real, y: real)
    HoverHandler { id: over }
    MouseArea {
        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: e => { if (e.button === Qt.RightButton) root.menu(e.x, e.y); else if (e.button === Qt.MiddleButton) Tasks.shut(root.toplevel); else root.chosen(); }
    }
    Preview {
        id: picture
        width: Math.round(Math.min(root.width, root.tall * root.shape)); height: Math.round(Math.min(root.tall, width / root.shape))
        x: Math.round((root.width - width) / 2); y: Math.round((root.tall - height) / 2)
        corner: 8; toplevel: root.toplevel
        running: root.running; eager: root.running && root.hovered && !Theme.eco
    }
    Rectangle { // a fine edge, brighter under the pointer
        anchors.fill: picture; radius: picture.corner; color: root.hovered ? "#0affffff" : "#00ffffff"
        border { width: 1; color: root.hovered ? "#73ffffff" : "#14ffffff" }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    }
    Rectangle {
        id: shut
        anchors { right: picture.right; top: picture.top; margins: 7 }
        width: 22; height: 22; radius: 11
        color: cross.containsMouse ? Theme.red : "#d0141416"; border { width: 1; color: "#2effffff" }
        opacity: root.hovered ? 1 : 0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Icon { anchors.centerIn: parent; name: "close"; size: 14; color: "#f4f4f5" }
        MouseArea { id: cross; anchors.fill: parent; hoverEnabled: true; onClicked: Tasks.shut(root.toplevel) }
    }
    AppIcon {
        id: badge
        x: 3; y: root.tall + 7; implicitSize: 16
        icon: Tasks.entry(root.toplevel)?.icon ?? root.toplevel?.wayland?.appId ?? ""
    }
    Label {
        x: 25; y: root.tall + 4; width: root.width - x - 4; height: 22
        text: root.toplevel?.title || Tasks.entry(root.toplevel)?.name || ""; textFormat: Text.PlainText; elide: Text.ElideRight
        font.pixelSize: 12; color: root.hovered || root.toplevel?.activated ? "#f4f4f5" : "#a8f4f4f5"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
}
