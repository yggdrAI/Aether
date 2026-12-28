import QtQuick
import qs.core
// A setting that is a number
Item {
    id: root
    property string key
    property string title
    property string unit: ""
    property real from: 0
    property real to: 100
    property real step: 1
    property var show: v => v + unit
    property var held: null
    property var given: null // a value that is not a setting of its own
    signal picked(real v)
    readonly property real value: held ?? given ?? D.conf[key] ?? from
    width: parent?.width ?? 300; height: 48
    T { width: parent.width - 90; height: 22; text: root.title; color: O.dim; font.pixelSize: 12 }
    T { anchors.right: parent.right; height: 22; text: root.show(+root.value.toFixed(3)); font.pixelSize: 12 }
    Rectangle { y: 33; width: parent.width; height: 3; radius: 1; color: O.ink_(0.11); Rectangle { width: knob.x + 7; height: 3; radius: 1; color: O.ink_(0.85) } }
    Rectangle { id: knob; y: 27; x: (Math.max(root.from, Math.min(root.to, root.value)) - root.from) / (root.to - root.from) * (root.width - 14); width: 14; height: 14; radius: 7; color: O.ink }
    MouseArea { y: 20; width: parent.width; height: 28; preventStealing: true; function at(e: var): void { root.held = Math.max(root.from, Math.min(root.to, Math.round((root.from + Math.max(0, Math.min(1, (e.x - 7) / (width - 14))) * (root.to - root.from)) / root.step) * root.step)); } onPressed: e => at(e); onPositionChanged: e => at(e); onReleased: { const v = +root.held.toFixed(3); if (root.key) D.set(root.key, v); else root.picked(v); root.held = null; } }
}
