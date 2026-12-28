import QtQuick
import qs.components

// One entry of a list: icon, name, a word at the end; coloured when it is the one in use
Rectangle {
    id: root
    property string icon
    property string picture // an app's own icon instead
    property string title
    property string word
    property bool on: false
    signal clicked()
    width: parent?.width ?? 0; height: 34; radius: 10
    color: area.containsMouse ? Theme.surfaceHover : "transparent"
    activeFocusOnTab: true
    Accessible.role: Accessible.Button; Accessible.name: title
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Ring {}
    Lucide { visible: root.icon !== ""; x: 9; anchors.verticalCenter: parent.verticalCenter; size: 15; name: root.icon; color: root.on ? Tone.on : Theme.textMuted }
    AppIcon { visible: root.picture !== ""; x: 7; anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; icon: root.picture }
    Label { x: 34; width: parent.width - 44 - (end.text ? end.implicitWidth + 8 : 0); height: 34; font.pixelSize: 12; text: root.title; textFormat: Text.PlainText; color: root.on ? Theme.text : Theme.ink(0.86) }
    Label { id: end; anchors { right: parent.right; rightMargin: 10 } height: 34; font.pixelSize: 11; color: root.on ? Tone.on : Theme.textFaint; text: root.word }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
