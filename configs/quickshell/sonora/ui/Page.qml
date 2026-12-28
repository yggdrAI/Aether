import QtQuick
Flickable {
    id: root
    default property alias content: col.data
    property alias spacing: col.spacing
    contentHeight: col.height + 30; boundsBehavior: Flickable.StopAtBounds; clip: true
    Column { id: col; width: root.width - 14; spacing: 16 }
    Rectangle { parent: root; anchors.right: parent.right; width: 3; radius: 2; color: O.ink_(0.2); visible: root.contentHeight > root.height + 1; y: root.visibleArea.yPosition * root.height; height: root.visibleArea.heightRatio * root.height }
}
