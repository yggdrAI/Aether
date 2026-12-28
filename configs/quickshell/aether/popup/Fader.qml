import QtQuick
import qs.components

// Thin slider. It follows the finger, not the slightly later answer of what it controls.
Item {
    id: root
    property real value: 0
    property bool dim: false
    property color tint: Theme.ink(0.72)
    property string label
    property real held: 0
    readonly property bool dragging: area.pressed
    readonly property real level: Math.max(0, Math.min(1, area.pressed ? held : value))
    signal moved(real value)
    signal dropped(real value) // once, when it is let go
    height: 18
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider; Accessible.name: label
    function put(v: real): void { held = Math.max(0, Math.min(1, v)); moved(held); }
    Keys.onLeftPressed: { put(level - 0.05); dropped(held); }
    Keys.onRightPressed: { put(level + 0.05); dropped(held); }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Theme.ink(0.13)
        Rectangle {
            width: parent.width * root.level; height: 4; radius: 2; color: root.dim ? Theme.ink(0.26) : root.tint
            Behavior on width { enabled: !area.pressed; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Rectangle { // knob
                visible: root.enabled
                x: parent.width - root.level * width; anchors.verticalCenter: parent.verticalCenter
                width: 12; height: 12; radius: 6; color: root.dim ? Theme.textFaint : Theme.text
                border { width: root.activeFocus ? 2 : 0; color: Tone.on }
                scale: area.containsMouse || area.pressed || root.activeFocus ? 1 : 0.72
                Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent; hoverEnabled: true; preventStealing: true
        function go(x: real): void { root.put((x - 6) / (width - 12)); }
        onPressed: e => { root.forceActiveFocus(Qt.MouseFocusReason); go(e.x); }
        onPositionChanged: e => { if (pressed) go(e.x); }
        onReleased: root.dropped(root.held)
        onWheel: e => { root.put(root.level + (e.angleDelta.y > 0 ? 0.05 : -0.05)); root.dropped(root.held); }
    }
}
