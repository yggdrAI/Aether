import QtQuick
import qs.components
import qs.core

// A shortcut in a list
Rectangle {
    id: root
    property var item: ({})
    property bool chosen: false
    property bool plain: false // quick view
    signal clicked()
    signal doubled()
    width: parent?.width ?? 0; height: 46; radius: 12
    color: chosen ? Theme.surfaceActive : hover.containsMouse ? Theme.surfaceHover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked(); onDoubleClicked: root.doubled() }
    Loader { id: art; x: 10; anchors.verticalCenter: parent.verticalCenter; sourceComponent: root.item.icon ? pic : sym
        Component { id: pic; AppIcon { implicitSize: 26; icon: root.item.icon; opacity: root.item.on ? 1 : 0.4 } }
        Component { id: sym; Icon { width: 26; name: Store.icons[root.item.cat] ?? "bolt"; size: 20; color: root.item.on ? Theme.textMuted : Theme.textFaint } } }
    Column {
        x: 48; anchors.verticalCenter: parent.verticalCenter; width: Math.max(60, side.x - x - 12); spacing: 1
        Label { width: parent.width; text: root.item.name ?? ""; textFormat: Text.PlainText; color: root.item.on ? Theme.text : Theme.textFaint }
        Label { width: parent.width; text: [root.item.src === "app" ? root.item.appName : root.item.cat, root.item.group, root.item.desc].filter(x => x).join("  ·  "); textFormat: Text.PlainText; color: Theme.textFaint; font.pixelSize: 11 }
    }
    Row {
        id: side
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 8
        Icon { visible: root.item.clash || root.item.problem !== ""; height: 24; name: "error"; size: 17; color: Theme.red }
        Tag { anchors.verticalCenter: parent.verticalCenter; visible: !root.plain && text !== ""; text: ({ changed: "Changed", custom: "Yours", off: "Off", waiting: "Waiting" })[root.item.state] ?? (root.item.on ? "" : "Off") }
        Icon { visible: !root.plain && !root.item.editable; height: 24; name: "lock"; size: 15; color: Theme.textFaint }
        Combo { caps: root.item.caps ?? []; faint: !root.item.on }
    }
}
