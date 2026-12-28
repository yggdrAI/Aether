import QtQuick
import QtQuick.Window
// One of many: opens a small list over everything
Rectangle {
    id: root
    property var options: []
    property var value
    property string hint: "–"
    signal picked(var v)
    property bool open: false
    implicitWidth: 180; implicitHeight: 30; radius: 15; color: O.ink_(m.containsMouse ? 0.12 : 0.06); opacity: enabled ? 1 : 0.4
    T { x: 12; width: parent.width - 38; height: parent.height; text: root.options.find(o => o[0] === root.value)?.[1] ?? root.hint; font.pixelSize: 12 }
    L { anchors { right: parent.right; rightMargin: 10 } height: parent.height; name: "chevron-down"; size: 14; color: O.dim }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = !root.open }
    Loader { active: root.open; sourceComponent: MouseArea { id: shade; parent: root.Window.contentItem; anchors.fill: parent; z: 5000; onClicked: root.open = false; onWheel: root.open = false
        Rectangle { readonly property point at: root.mapToItem(shade, 0, root.height + 4); x: Math.min(at.x, shade.width - width - 8); y: Math.max(8, Math.min(at.y, shade.height - height - 8)); width: Math.max(root.width, 170); height: Math.min(320, l.contentHeight + 12); radius: 14; color: "#fa14171b"; border { width: 1; color: O.ink_(0.13) }
            ListView { id: l; anchors { fill: parent; margins: 6 } clip: true; model: root.options; boundsBehavior: Flickable.StopAtBounds; delegate: Rectangle { id: li; required property var modelData; width: l.width; height: 28; radius: 9; color: h.containsMouse ? O.ink_(0.1) : "transparent"; T { x: 10; width: parent.width - 34; height: 28; text: li.modelData[1]; font.pixelSize: 12 } L { visible: li.modelData[0] === root.value; anchors { right: parent.right; rightMargin: 9 } height: 28; name: "check"; size: 13; color: O.acc } MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; onClicked: { root.open = false; root.picked(li.modelData[0]); } } } } } } }
}
