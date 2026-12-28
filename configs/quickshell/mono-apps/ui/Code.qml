import QtQuick
import qs.components

// Scrolling fixed-width text: logs, recipes, entries
Rectangle {
    id: root
    property alias text: body.text
    property bool follow: false
    property bool wrap: true
    radius: 12; color: Qt.alpha(Theme.inverse, 0.32); border { width: 1; color: Theme.border } clip: true
    Flickable {
        id: view
        anchors { fill: parent; margins: 12 } contentHeight: body.implicitHeight; contentWidth: root.wrap ? width : body.implicitWidth; boundsBehavior: Flickable.StopAtBounds; clip: true
        onContentHeightChanged: if (root.follow) contentY = Math.max(0, contentHeight - height)
        TextEdit { id: body; width: root.wrap ? view.width : implicitWidth; readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText; wrapMode: root.wrap ? TextEdit.WrapAnywhere : TextEdit.NoWrap; color: Theme.textMuted; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk; font { family: "monospace"; pixelSize: 12 } }
    }
    Scroll { view: view }
}
