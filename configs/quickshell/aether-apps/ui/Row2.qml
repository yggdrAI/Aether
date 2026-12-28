import QtQuick
import qs.components

// List row: icon or symbol, title, note, and whatever belongs on the right
Rectangle {
    id: root
    property string icon        // application icon
    property string symbol
    property string title
    property string note
    property bool chosen: false
    property bool clickable: true
    property bool aether: false
    default property alias side: slot.data
    signal clicked(var mouse)
    width: parent?.width ?? 0; height: note ? 50 : 40; radius: 12
    color: chosen ? Theme.surfaceActive : hover.hovered && clickable ? Theme.surfaceHover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    HoverHandler { id: hover }
    MouseArea { anchors.fill: parent; enabled: root.clickable; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => root.clicked(e) }
    Loader { id: art; x: 10; anchors.verticalCenter: parent.verticalCenter; active: root.icon !== "" || root.symbol !== ""; sourceComponent: root.icon ? pic : sym
        Component { id: pic; AppIcon { implicitSize: 28; icon: root.icon } }
        Component { id: sym; Icon { width: 28; name: root.symbol; size: 20; color: Theme.textMuted } } }
    Column {
        x: art.active ? 48 : 12; width: Math.max(40, slot.x - x - 10); anchors.verticalCenter: parent.verticalCenter; spacing: 1
        Label { width: parent.width; text: root.title; textFormat: Text.PlainText; font.family: root.aether ? "monospace" : Theme.font }
        Label { width: parent.width; visible: text !== ""; text: root.note; textFormat: Text.PlainText; color: Theme.textFaint; font.pixelSize: 11 }
    }
    Row { id: slot; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 6 }
}
