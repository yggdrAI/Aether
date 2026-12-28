import QtQuick
// Where one is in a long list; can be dragged
Item {
    id: root
    property Flickable of
    anchors.right: parent?.right; width: 8; height: parent?.height ?? 0; visible: of && of.contentHeight > of.height + 1
    Rectangle { id: k; x: 3; width: m.containsMouse || m.pressed ? 5 : 3; radius: 2; color: O.ink_(m.pressed ? 0.45 : 0.22); height: Math.max(30, (root.of?.visibleArea.heightRatio ?? 1) * root.height); y: (root.of ? root.of.contentY / Math.max(1, root.of.contentHeight - root.of.height) : 0) * (root.height - height) }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; preventStealing: true; function to(p: real): void { root.of.contentY = Math.max(0, Math.min(1, (p - k.height / 2) / (root.height - k.height))) * (root.of.contentHeight - root.of.height); } onPressed: e => to(e.y); onPositionChanged: e => { if (pressed) to(e.y); } }
}
