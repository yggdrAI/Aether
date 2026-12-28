import QtQuick
import qs.components
// A line to pull: volume, progress without an outline
Item {
    id: root
    property real value: 0
    property bool thick: false
    signal moved(real v)
    signal settled(real v)
    implicitHeight: 24; opacity: enabled ? 1 : 0.4; property real pull: -1; readonly property real shown: pull >= 0 ? pull : Math.max(0, Math.min(1, value || 0)); readonly property real h: m.containsMouse || pull >= 0 ? 6 : 4
    activeFocusOnTab: true; Keys.onLeftPressed: { moved(Math.max(0, value - 0.05)); settled(Math.max(0, value - 0.05)); } Keys.onRightPressed: { moved(Math.min(1, value + 0.05)); settled(Math.min(1, value + 0.05)); }
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: root.h; radius: height / 2; color: O.ink_(root.activeFocus ? 0.26 : 0.16); Behavior on height { NumberAnimation { duration: Theme.ms(120) } }
        Rectangle { height: parent.height; radius: height / 2; width: parent.width * root.shown; color: O.ink } }
    Rectangle { x: parent.width * root.shown - 7; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: O.ink; scale: m.containsMouse || root.pull >= 0 ? 1 : 0; Behavior on scale { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutCubic } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; preventStealing: true; function at(x) { return Math.max(0, Math.min(1, x / width)); } onPressed: e => { root.pull = at(e.x); root.moved(root.pull); } onPositionChanged: e => { if (pressed) { root.pull = at(e.x); root.moved(root.pull); } } onReleased: { root.settled(root.pull); root.pull = -1; } onWheel: e => { const v = Math.max(0, Math.min(1, root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))); root.moved(v); root.settled(v); } }
}
