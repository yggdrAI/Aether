import QtQuick
Item {
    id: root
    property string name: ""
    property string value: ""
    property color color: O.ink
    width: parent?.width ?? 200; height: 27
    T { height: parent.height; width: parent.width - v.width - 8; text: root.name; color: O.dim; font.pixelSize: 12 }
    T { id: v; height: parent.height; anchors.right: parent.right; width: Math.min(implicitWidth, parent.width * 0.74); text: root.value; color: root.value.startsWith("–") ? O.faint : root.color; font.pixelSize: 12; horizontalAlignment: Text.AlignRight }
}
