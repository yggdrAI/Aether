import QtQuick
import qs.components

// One key
Rectangle {
    id: root
    property string text
    property real size: 24
    property bool lit: false
    property bool faint: false
    implicitHeight: size; implicitWidth: Math.max(size, cap.implicitWidth + size * 0.62)
    radius: size * 0.28
    color: lit ? Theme.text : Theme.surfaceHover
    border { width: 1; color: lit ? "transparent" : Theme.borderBright }
    opacity: faint ? 0.45 : 1
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Rectangle { visible: !root.lit; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: root.radius; rightMargin: root.radius; bottomMargin: 1 } height: Math.max(1, root.size / 16); radius: height / 2; color: Theme.borderBright }
    Label { id: cap; anchors.centerIn: parent; text: root.text; font { pixelSize: Math.round(root.size * 0.47); weight: Font.DemiBold } color: root.lit ? Theme.inverse : Theme.text }
}
