import QtQuick
import qs.components
// A value that moves to its new reading, but only if one would see it move
QtObject {
    id: root
    property real to: 0
    property real least: 0.02
    property real value: 0
    property bool begun: false
    onToChanged: { if (!begun || O.still || Math.abs(to - value) < least) { go.stop(); value = to; begun = true; } else { go.from = value; go.to = to; go.restart(); } }
    property NumberAnimation go: NumberAnimation { target: root; property: "value"; duration: Theme.ms(220); easing.type: Easing.OutCubic }
}
