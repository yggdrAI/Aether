import QtQuick
// A key, as printed on it
Item {
    id: root
    property string text: ""
    implicitWidth: Math.max(19, t.implicitWidth + 10); implicitHeight: 19
    Rectangle { anchors.fill: parent; radius: C.rKey; color: C.ink_(0.05); border { width: 1; color: C.ink_(0.085) } }
    Rectangle { x: 3; width: parent.width - 6; height: 1; color: C.ink_(0.1) } // light on its upper edge
    T { id: t; anchors.centerIn: parent; text: root.text; color: C.dim; font { pixelSize: C.tiny; weight: Font.Medium } }
}
