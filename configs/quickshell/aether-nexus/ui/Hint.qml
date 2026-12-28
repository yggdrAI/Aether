import QtQuick
import qs.core
// What a key does, and the key. Can be clicked as well.
Item {
    id: root
    property string key
    property string text
    signal used()
    implicitWidth: r.width + 14; implicitHeight: 27
    Rectangle { anchors.fill: parent; radius: 8; color: C.hover; opacity: m.containsMouse ? 1 : 0; Behavior on opacity { Ease { duration: C.quick } } }
    Row { id: r; anchors.centerIn: parent; spacing: 7
        T { height: 19; text: root.text; color: m.containsMouse ? C.ink : C.dim; font.pixelSize: C.small }
        Row { spacing: 3; Repeater { model: N.pretty(root.key).split(" ").filter(k => k); Cap { required property string modelData; text: ({ Enter: "↵", Tab: "⇥", Shift: "⇧", Left: "←", Right: "→", Up: "↑", Down: "↓" })[modelData] ?? modelData } } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.used() }
}
