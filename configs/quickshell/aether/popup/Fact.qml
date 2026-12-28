import QtQuick
import qs.components

// Name and value on one line; gone if there is no value
Item {
    id: root
    property string name
    property string value
    width: parent?.width ?? 0; height: 24; visible: value !== ""
    Label { x: 4; height: 24; text: root.name; font.pixelSize: 12; color: Theme.textMuted }
    Label { anchors { right: parent.right; rightMargin: 4 } height: 24; text: root.value; font.pixelSize: 12 }
}
