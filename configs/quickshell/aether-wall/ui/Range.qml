import QtQuick
import qs.components

// Thin slider with a label and its value. "moved" fires while dragging.
Item {
    id: root
    property string label
    property real from: 0
    property real to: 1
    property real step: 0.01
    property real value: 0
    property string text: Math.round(value * 100) + "%"
    signal moved(real value)
    implicitHeight: 40
    readonly property real level: Math.max(0, Math.min(1, (value - from) / (to - from)))
    function put(v: real): void { const r = Math.round(v / step) * step; moved(Math.max(from, Math.min(to, r))); }
    activeFocusOnTab: true
    Keys.onLeftPressed: put(value - step)
    Keys.onRightPressed: put(value + step)
    Label { text: root.label; font.pixelSize: 12; color: Theme.textMuted; height: 18 }
    Label { anchors.right: parent.right; text: root.text; font.pixelSize: 12; height: 18 }
    Rectangle {
        id: track
        y: 26; width: parent.width; height: 4; radius: 2; color: Theme.ink(0.14)
        Rectangle { width: parent.width * root.level; height: 4; radius: 2; color: Theme.text }
        Rectangle { x: (parent.width - 14) * root.level; y: -5; width: 14; height: 14; radius: 7; color: Theme.text; border { width: root.activeFocus ? 3 : 0; color: Theme.textFaint } }
    }
    MouseArea { y: 18; width: parent.width; height: 22; preventStealing: true; function go(x: real): void { root.put(root.from + Math.max(0, Math.min(1, (x - 7) / (width - 14))) * (root.to - root.from)); } onPressed: e => go(e.x); onPositionChanged: e => go(e.x) }
}
