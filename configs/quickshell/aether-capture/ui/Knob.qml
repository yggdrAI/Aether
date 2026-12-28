import QtQuick
// A slider with its value beside it. `moved` while dragging, `chosen` when let go.
Item {
    id: root
    property real from: 0
    property real to: 1
    property real step: 0
    property real value: 0
    property string unit: ""
    property int places: 0
    property real shown: value
    property int label: 52
    signal moved(real v)
    signal chosen(real v)
    onValueChanged: if (!m.pressed) shown = value
    implicitWidth: 200; implicitHeight: 28; opacity: enabled ? 1 : 0.4
    readonly property real at: Math.max(0, Math.min(1, (shown - from) / (to - from)))
    Item { id: bar; width: parent.width - root.label; height: parent.height
        Rectangle { y: 12; width: parent.width; height: 4; radius: 2; color: O.ink_(0.12) } Rectangle { y: 12; width: k.x + 7; height: 4; radius: 2; color: O.acc }
        Rectangle { id: k; x: root.at * (bar.width - 14); y: 7; width: 14; height: 14; radius: 7; color: O.ink; scale: m.pressed ? 1.18 : 1; Behavior on scale { NumberAnimation { duration: O.ms(110) } } }
        MouseArea { id: m; anchors.fill: parent; preventStealing: true; function put(x: real): void { let v = root.from + Math.max(0, Math.min(1, (x - 7) / (bar.width - 14))) * (root.to - root.from); if (root.step) v = Math.round(v / root.step) * root.step; root.shown = Math.max(root.from, Math.min(root.to, v)); root.moved(root.shown); } onPressed: e => put(e.x); onPositionChanged: e => put(e.x); onReleased: root.chosen(root.shown) } }
    N { visible: root.label > 0; anchors.right: parent.right; width: root.label - 8; height: parent.height; horizontalAlignment: Text.AlignRight; text: root.shown.toFixed(root.places) + root.unit }
}
