import QtQuick
import qs.components

// Name on the left, selectable value on the right
Item {
    id: root
    property string title
    property string text
    property bool aether: false
    visible: text !== ""
    width: parent?.width ?? 0; implicitHeight: Math.max(22, value.implicitHeight + 4)
    Label { width: 130; height: 22; text: root.title; color: Theme.textFaint; font.pixelSize: 12 }
    TextEdit { id: value; x: 140; y: 3; width: parent.width - 140; text: root.text; textFormat: TextEdit.PlainText; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk; font { family: root.aether ? "monospace" : Theme.font; pixelSize: 12; weight: Font.Medium } }
}
