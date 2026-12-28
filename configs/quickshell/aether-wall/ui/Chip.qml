import QtQuick
import qs.components

// Small choice: filled when on
Rectangle {
    id: root
    property string text
    property string icon
    property bool on: false
    property bool danger: false
    signal clicked(var mouse)
    implicitHeight: 28; implicitWidth: row.implicitWidth + (text ? 22 : 12); radius: 9
    opacity: enabled ? 1 : 0.4
    color: on ? Theme.text : mouse.pressed ? Theme.surfaceActive : mouse.containsMouse ? Theme.surfaceHover : Theme.surface
    border { width: 1; color: activeFocus ? Theme.text : on ? "transparent" : Theme.border }
    activeFocusOnTab: true
    Keys.onSpacePressed: clicked(null)
    Keys.onReturnPressed: clicked(null)
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    readonly property color ink: on ? Theme.inverse : danger ? Theme.red : Theme.text
    Row {
        id: row
        anchors.centerIn: parent; spacing: 5
        Icon { visible: root.icon !== ""; name: root.icon; size: 16; height: 28; fill: root.on ? 1 : 0; color: root.ink }
        Label { visible: root.text !== ""; text: root.text; height: 28; font.pixelSize: 12; color: root.ink }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: e => root.clicked(e) }
}
