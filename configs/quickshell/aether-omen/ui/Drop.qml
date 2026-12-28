import QtQuick
import qs.components
// One of many: opens a small list over everything
Rectangle {
    id: root
    property var options: []
    property var value
    signal picked(var v)
    property bool open: false
    implicitWidth: 180; implicitHeight: 30; radius: 15; z: open ? 100 : 0; color: O.ink_(m.containsMouse ? 0.1 : 0.05)
    T { x: 12; width: parent.width - 40; height: parent.height; text: root.options.find(o => o[0] === root.value)?.[1] ?? "–"; font.pixelSize: 12 }
    Icon { anchors { right: parent.right; rightMargin: 8 } height: parent.height; name: "expand_more"; size: 17; color: O.dim }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = !root.open }
    Loader { active: root.open; sourceComponent: MouseArea { id: shade; parent: { let p = root; while (p.parent) p = p.parent; return p; } anchors.fill: parent; z: 5000; onClicked: root.open = false; onWheel: root.open = false
        Rectangle { readonly property point at: root.mapToItem(shade, 0, root.height + 4); x: Math.min(at.x, shade.width - width - 8); y: Math.min(at.y, shade.height - height - 8); width: Math.max(root.width, 180); height: Math.min(300, l.contentHeight + 12); radius: 16; color: "#f814161a"; border { width: 1; color: O.ink_(0.16) }
            ListView { id: l; anchors { fill: parent; margins: 6 } clip: true; model: root.options; boundsBehavior: Flickable.StopAtBounds; delegate: Rectangle { id: li; required property var modelData; width: l.width; height: 28; radius: 10; color: h.containsMouse ? O.ink_(0.1) : "transparent"; T { x: 10; width: parent.width - 20; height: 28; text: li.modelData[1]; color: li.modelData[0] === root.value ? O.acc : O.ink; font.pixelSize: 12 } MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; onClicked: { root.open = false; root.picked(li.modelData[0]); } } } } } } }
}
