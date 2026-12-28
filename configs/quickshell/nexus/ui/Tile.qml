import QtQuick
import qs.components
import qs.core
// One application or folder, half a line wide, or one emoji
Item {
    id: root
    property int at: 0
    readonly property var it: N.items[at] ?? null
    readonly property bool on: at === N.sel
    readonly property bool emoji: it?.kind === "emoji"
    Pic { visible: !!root.it?.img; x: C.s3; anchors.verticalCenter: parent.verticalCenter; icon: root.it?.img ?? ""; lit: root.on }
    Icon { visible: !root.it?.img && !root.emoji; x: C.s3; width: 24; height: parent.height; size: 21; name: root.emoji ? "" : root.it?.icon || "chevron_right"; color: root.on ? C.ink : C.dim }
    Text { visible: root.emoji; anchors.centerIn: parent; text: root.emoji ? root.it.icon : ""; font { family: "Noto Color Emoji"; pixelSize: 25 } scale: root.on ? 1.14 : 1; Behavior on scale { Ease {} } }
    Hit { visible: !root.emoji; x: 48; width: parent.width - 48 - (dot.visible ? 32 : 14); height: parent.height; say: root.emoji ? "" : root.it?.title ?? ""; lit: root.on }
    Rectangle { id: dot; visible: root.it?.on ?? false; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } width: 5; height: 5; radius: 3; color: C.ice }
    MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: e => { if (N.moved(mapToItem(null, e.x, e.y)) && !root.on) { N.touched = true; N.sel = root.at; } }
        onClicked: e => { N.touched = true; N.sel = root.at; if (e.button === Qt.RightButton) N.menu(); else N.run(""); } }
}
