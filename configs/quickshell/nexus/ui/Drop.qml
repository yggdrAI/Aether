import QtQuick
import qs.components
import qs.core
// One of many: a button with a list below it
Rectangle {
    id: root
    property var options: [] // [value, label]
    property var value
    signal picked(var v)
    implicitWidth: 130; implicitHeight: 34; radius: 7; color: C.ink_(m.containsMouse ? 0.11 : 0.06)
    T { x: 11; width: parent.width - 36; height: parent.height; text: root.options.find(o => o[0] === root.value)?.[1] ?? String(root.value ?? "Choose") }
    Icon { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } name: "expand_more"; size: 17; color: C.dim }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pop.active = true }
    Loader { id: pop; active: false; parent: N.hub; anchors.fill: parent; z: 50
        sourceComponent: MouseArea { onClicked: pop.active = false; onWheel: w => w.accepted = true
            Rectangle { id: box; readonly property point at: root.mapToItem(N.hub, 0, root.height + 5); readonly property real tall: Math.min(230, root.options.length * 32 + 8); x: at.x; y: at.y + tall > N.hub.height - 8 ? Math.max(8, at.y - tall - root.height - 10) : at.y; width: Math.max(root.width, 170); height: tall; radius: 8; color: "#191b20"; border { width: 1; color: C.ink_(0.16) }
                Scroll { anchors { fill: parent; margins: 4 } contentHeight: cl.height; Column { id: cl; width: parent.width; Repeater { model: root.options; Rectangle { required property var modelData; width: cl.width; height: 32; radius: 8; color: h.containsMouse ? C.ink_(0.12) : "transparent"; T { x: 9; width: parent.width - 18; height: 32; text: modelData[1]; color: modelData[0] === root.value ? C.ink : C.dim } MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; onClicked: { pop.active = false; root.picked(modelData[0]); } } } } } } } }
    }
}
