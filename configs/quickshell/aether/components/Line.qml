import QtQuick

// One row of a list: icon, name, a word about it, and what you put at its end
Rectangle {
    id: root
    property string icon
    property string app       // an app's own icon instead of a symbol
    property string title
    property string detail
    property string word      // at the end
    property bool on: false
    property bool still: false // nothing happens on a click
    property alias end: end.data
    signal clicked()
    width: parent?.width ?? 0; implicitHeight: detail ? 46 : 40; radius: 12
    color: mouse.containsMouse && !still ? Theme.surfaceHover : "transparent"
    activeFocusOnTab: !still
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Ring {}
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: !root.still; onClicked: root.clicked() }
    Badge { x: 6; anchors.verticalCenter: parent.verticalCenter; visible: !root.app; icon: root.icon; on: root.on }
    AppIcon { x: 6; anchors.verticalCenter: parent.verticalCenter; visible: !!root.app; icon: root.app; implicitSize: 28 }
    Column {
        anchors.verticalCenter: parent.verticalCenter; x: 44; width: root.width - 54 - Math.max(end.width, tail.visible ? tail.implicitWidth : 0) - 8; spacing: 1
        Label { width: parent.width; text: root.title; font.pixelSize: 12; textFormat: Text.PlainText }
        Label { width: parent.width; visible: text !== ""; text: root.detail; font.pixelSize: 11; color: Theme.textFaint; textFormat: Text.PlainText }
    }
    Label { id: tail; visible: root.word !== ""; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: root.word; font.pixelSize: 11; color: Theme.textFaint }
    Row { id: end; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } spacing: 6 }
}
