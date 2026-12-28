import QtQuick
// One setting: what it is on the left, what one chooses on the right
Item {
    id: root
    property string title: ""
    property string hint: ""
    default property alias content: r.data
    width: parent?.width ?? 0; height: Math.max(44, tx.height + 14, r.height + 14)
    Column { id: tx; anchors.verticalCenter: parent.verticalCenter; width: parent.width - r.width - 20; spacing: 1; T { width: parent.width; text: root.title } P { visible: !!root.hint; text: root.hint; color: O.faint; font.pixelSize: 12; lineHeight: 1.2 } }
    Row { id: r; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8 }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: O.ink_(0.05) }
}
