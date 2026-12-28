import QtQuick
import Quickshell.Services.Pipewire
import qs.components

// How loud something is right now. Measures only while it can be seen.
Item {
    id: root
    property var node: null
    property bool active: false
    implicitHeight: 5
    PwNodePeakMonitor { id: peak; node: root.node; enabled: root.active && root.visible && root.node !== null }
    // Ears hear in decibels: 0 is -54 dB, 1 is full
    property real level: { const p = peak.peak; return p > 0.002 ? Math.min(1, 1 + 20 * Math.log(p) / Math.LN10 / 54) : 0; }
    Behavior on level { NumberAnimation { duration: Theme.ms(90) } }
    Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.ink(0.1) }
    Rectangle { height: parent.height; radius: height / 2; width: Math.max(root.level > 0.01 ? height : 0, parent.width * root.level); color: root.level > 0.96 ? Theme.red : Theme.accent }
}
