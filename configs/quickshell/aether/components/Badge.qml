import QtQuick

// Round list icon: coloured when its item is the active one
Rectangle {
    id: root
    property string icon
    property bool on: false
    property color tint: Theme.accent
    property string line // a Lucide icon instead, in the quiet style of the status menus
    width: 28; height: 28; radius: 14
    color: line ? "transparent" : on ? tint : Theme.ink(0.13)
    Behavior on color { ColorAnimation { duration: Theme.normal } }
    Lucide { visible: root.line !== ""; anchors.centerIn: parent; name: root.line; size: 15; color: root.on ? Tone.on : Theme.textMuted }
    Icon { visible: root.line === ""; anchors.centerIn: parent; name: root.icon; size: 16; fill: 1; color: root.on ? Theme.accentInk : Theme.text }
}
