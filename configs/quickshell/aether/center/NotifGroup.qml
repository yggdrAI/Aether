import QtQuick
import Quickshell
import qs.components
import qs.services

// Everything from one app. Closed it shows the newest, with the others as a stack behind it.
Column {
    id: root
    required property string modelData
    property date now
    signal settings(string id)
    property var g: null
    readonly property var latest: Notifs.group(modelData)
    onLatestChanged: if (latest) g = latest
    Component.onCompleted: { g = latest; if (g?.entries.some(e => e.key === Notifs.replyTo)) open = true; }
    readonly property int count: g?.entries.length ?? 0
    property bool open: false
    spacing: 6

    Label { visible: text !== ""; text: root.g?.heading ?? ""; height: 22; leftPadding: 4; font { pixelSize: 11; weight: Font.DemiBold } color: root.g?.rank === 3 ? Theme.red : Theme.textMuted }
    Item {
        id: head
        width: parent.width; height: 28
        activeFocusOnTab: root.count > 1
        Keys.onSpacePressed: root.open = !root.open
        Keys.onReturnPressed: root.open = !root.open
        Keys.onDeletePressed: Notifs.clearGroup(root.modelData)
        Ring { radius: 10 }
        HoverHandler { id: over }
        MouseArea { anchors.fill: parent; enabled: root.count > 1; onClicked: root.open = !root.open }
        AppIcon { x: 4; anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; icon: root.g?.icon || "dialog-information" }
        Label { id: name; x: 30; height: 28; width: Math.min(implicitWidth, parent.width - 150); text: root.g?.app ?? ""; font { pixelSize: 12; weight: Font.DemiBold } textFormat: Text.PlainText }
        Rectangle {
            visible: root.count > 1; x: name.x + name.width + 7; anchors.verticalCenter: parent.verticalCenter; width: n.implicitWidth + 12; height: 17; radius: 9; color: Theme.surfaceActive
            Label { id: n; anchors.centerIn: parent; text: root.count; font.pixelSize: 10 }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            Row {
                opacity: over.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                BarButton { onClicked: root.settings(root.modelData); Icon { name: "tune"; size: 15; height: 28 } }
                BarButton { onClicked: Notifs.clearGroup(root.modelData); Icon { name: root.count > 1 ? "clear_all" : "close"; size: 16; height: 28 } }
            }
            Icon { visible: root.count > 1; name: "expand_more"; width: 24; height: 28; color: Theme.textMuted; rotation: root.open ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.normal } } }
        }
    }
    Column {
        width: parent.width; spacing: 6
        move: Transition { NumberAnimation { property: "y"; duration: Theme.slow; easing.type: Easing.OutQuint } }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.normal } }
        Repeater {
            model: ScriptModel { values: root.g ? root.open ? root.g.entries : root.g.entries.slice(0, 1) : []; objectProp: "key" }
            NotifCard { required property var modelData; entry: modelData; grouped: true; width: root.width; now: root.now }
        }
    }
    Item { // the edges of the ones behind
        visible: root.count > 1 && !root.open; width: parent.width; height: visible ? 9 : 0
        Repeater {
            model: Math.max(0, Math.min(2, root.count - 1))
            Rectangle { required property int index; x: 12 + index * 12; y: -6 + index * 5 - height / 2; width: parent.width - 2 * x; height: 10; topLeftRadius: 0; topRightRadius: 0; radius: 9; color: Theme.ink(0.09 - index * 0.035) }
        }
        MouseArea { anchors { fill: parent; topMargin: -4 } onClicked: root.open = true }
    }
}
