import QtQuick
import qs.components

// Scrolling page of cards
Flickable {
    id: root
    default property alias content: col.data
    contentHeight: col.implicitHeight + 24; clip: true; boundsBehavior: Flickable.StopAtBounds
    Column { id: col; width: root.width - 10; spacing: 12 }
    Rectangle { parent: root; anchors.right: parent.right; visible: root.contentHeight > root.height; width: 3; radius: 2; color: Theme.borderBright; y: root.visibleArea.yPosition * root.height; height: root.visibleArea.heightRatio * root.height }
}
