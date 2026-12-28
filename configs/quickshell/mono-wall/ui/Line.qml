import QtQuick
import qs.components

// Setting: name and note on the left, its control on the right
Item {
    id: root
    property string title
    property string note
    default property alias control: slot.data
    width: parent?.width ?? 0
    implicitHeight: Math.max(slot.childrenRect.height, words.implicitHeight) + 4
    Column {
        id: words
        anchors.verticalCenter: parent.verticalCenter; width: parent.width - slot.childrenRect.width - 24; spacing: 1
        Label { width: parent.width; text: root.title }
        Label { width: parent.width; visible: text !== ""; text: root.note; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap }
    }
    Item { id: slot; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: childrenRect.width; height: childrenRect.height }
}
