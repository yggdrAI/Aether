import QtQuick
import qs.components

// Thin position marker for a Flickable; can be dragged
Rectangle {
    required property Flickable view
    parent: view.parent
    x: view.x + view.width - 3 + (view.width < parent.width ? 6 : 0); width: 3; radius: 2; color: Theme.borderBright
    visible: view.visible && view.contentHeight > view.height + 1
    height: Math.max(28, view.visibleArea.heightRatio * view.height); y: view.y + (view.height - height) * Math.min(1, view.visibleArea.yPosition / Math.max(0.0001, 1 - view.visibleArea.heightRatio))
    MouseArea { anchors { fill: parent; margins: -5 } property real from: 0; onPressed: e => from = e.y; onPositionChanged: e => { const p = mapToItem(view.parent, 0, e.y).y - from - view.y; view.contentY = view.originY + Math.max(0, Math.min(1, p / (view.height - parent.height))) * (view.contentHeight - view.height); } }
}
