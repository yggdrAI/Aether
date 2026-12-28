import QtQuick

Rectangle {
    id: root
    property string text
    property bool primary: false
    signal clicked()
    activeFocusOnTab: true
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Ring {}
    implicitWidth: label.implicitWidth + 24; implicitHeight: 28
    radius: 9
    color: primary ? (mouse.containsMouse ? Theme.accent : Theme.text) : mouse.containsMouse ? Theme.surfaceActive : Theme.surface
    border { width: 1; color: Theme.border }
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Label { id: label; anchors.centerIn: parent; text: root.text; font.pixelSize: 12; color: root.primary ? Theme.inverse : Theme.text }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
