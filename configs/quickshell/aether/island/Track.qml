import QtQuick
import qs.components
import qs.services

// A line that shows how far something is, and can be dragged if "live"
Item {
    id: root
    property real value: 0
    property bool live: true
    property bool dim: false
    property bool held: m.pressed
    property real drag: 0
    property color ink: Tint.w(0.95)
    property real thin: 5
    property bool late: false // only tell where it was let go
    signal moved(v: real)
    readonly property real now: Math.max(0, Math.min(1, held && late ? drag : value))
    implicitHeight: 18
    function at(x: real): real { return Math.max(0, Math.min(1, x / width)); }
    Rectangle {
        id: line
        readonly property bool thick: root.live && (m.containsMouse || root.held)
        anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: thick ? root.thin + 3 : root.thin; radius: height / 2; color: Tint.w(0.17)
        Behavior on height { NumberAnimation { duration: Theme.fast } }
        Rectangle { height: parent.height; radius: height / 2; width: root.now <= 0 ? 0 : Math.max(height, parent.width * root.now); color: root.dim ? Tint.w(0.35) : root.ink; Behavior on width { enabled: !root.held && !Island.still; NumberAnimation { duration: 110; easing.type: Easing.OutQuad } } }
    }
    MouseArea {
        id: m
        anchors.fill: parent; enabled: root.live; hoverEnabled: true; preventStealing: true
        function go(x: real): void { root.drag = root.at(x); if (!root.late) root.moved(root.drag); }
        onPressed: e => go(e.x)
        onPositionChanged: e => { if (pressed) go(e.x); }
        onReleased: e => { if (root.late) root.moved(root.at(e.x)); }
    }
}
