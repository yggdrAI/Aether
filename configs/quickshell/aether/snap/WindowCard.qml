import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import qs.tasks

// One window: live miniature, title, where it is, and its buttons.
// Used by the dock's previews and by snap assist.
Rectangle {
    id: root
    required property var toplevel // a HyprlandToplevel
    property bool actions: true
    property bool running: true    // aether-capture only while on screen
    readonly property string place: toplevel?.workspace?.name ?? ""
    readonly property bool minimised: place.startsWith("special:min-")
    readonly property bool focused: toplevel?.activated ?? false
    readonly property var entry: DesktopEntries.heuristicLookup(toplevel?.wayland?.appId ?? "")
    readonly property bool hovered: over.hovered
    signal chosen()
    signal menu(x: real, y: real)
    width: 200; height: 164; radius: 14
    color: hovered ? Theme.surfaceHover : focused ? Theme.surface : "transparent"
    border { width: 1; color: focused ? Qt.alpha(Theme.accent, 0.5) : hovered ? Theme.border : "transparent" }
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    HoverHandler { id: over }
    MouseArea { anchors.fill: parent; acceptedButtons: root.actions ? Qt.LeftButton | Qt.MiddleButton | Qt.RightButton : Qt.LeftButton; onClicked: e => { if (e.button === Qt.RightButton) root.menu(e.x, e.y); else if (e.button === Qt.MiddleButton) Tasks.shut(root.toplevel); else root.chosen(); } }

    Image {
        readonly property string icon: root.entry?.icon ?? root.toplevel?.wayland?.appId ?? ""
        x: 9; y: 8; width: 16; height: 16; sourceSize: Qt.size(32, 32); asynchronous: true
        source: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable")
    }
    Label { x: 30; y: 5; height: 22; width: parent.width - 38 - (buttons.visible ? 48 : 0); text: root.toplevel?.title || root.entry?.name || ""; font.pixelSize: 11; textFormat: Text.PlainText }
    Row {
        id: buttons
        visible: root.actions && root.hovered
        anchors { right: parent.right; rightMargin: 5 } y: 5
        CardButton { icon: root.minimised ? "open_in_full" : "remove"; onClicked: root.minimised ? root.chosen() : Compositor.minimise(root.toplevel) }
        CardButton { icon: "close"; danger: true; onClicked: root.toplevel.wayland.close() }
    }
    Preview {
        readonly property real shape: Tasks.aspect(root.toplevel)
        width: Math.min(184, 104 * shape); height: Math.min(104, 184 / shape); x: 8 + (184 - width) / 2; y: 31 + (104 - height) / 2
        corner: 8; toplevel: root.toplevel; running: root.running; eager: root.running && root.hovered; every: 500
        opacity: root.minimised ? 0.7 : 1
    }
    Row {
        x: 10; y: 138; spacing: 5
        Rectangle { visible: root.focused; width: 5; height: 5; radius: 2.5; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
        Label {
            height: 20; font.pixelSize: 10; color: Theme.textMuted
            text: root.minimised ? `Minimised  ·  workspace ${root.place.slice(12)}` : (root.focused ? "Focused  ·  " : "") + (root.place.startsWith("special:") ? root.place.slice(8) : `Workspace ${root.place}`)
        }
    }
    component CardButton: Rectangle {
        id: b
        property string icon
        property bool danger: false
        signal clicked()
        width: 24; height: 22; radius: 7
        color: !m.containsMouse ? "transparent" : danger ? Qt.alpha(Theme.red, 0.75) : Theme.surfaceActive
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Icon { anchors.centerIn: parent; name: b.icon; size: 14 }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
    }
}
