import QtQuick
import Quickshell.Services.Pipewire
// The real loudness of a source. It listens only while it can be seen, because listening switches a microphone on.
Item {
    id: root
    property var node: null
    property bool on: true
    property real level: 0
    readonly property real db: level > 0 ? 20 * Math.log10(level) : -60
    implicitWidth: 160; implicitHeight: 6
    PwObjectTracker { objects: root.node ? [root.node] : [] }
    PwNodePeakMonitor { node: root.node; enabled: root.on && root.visible && root.node !== null; onPeakChanged: root.level = Math.max(peak, root.level * 0.86) }
    Timer { running: root.on && root.visible && root.level > 0.0005; interval: 50; repeat: true; onTriggered: root.level *= 0.88 }
    Rectangle { anchors.fill: parent; radius: height / 2; color: O.ink_(0.1) }
    Rectangle { height: parent.height; radius: height / 2; width: parent.width * Math.max(0, Math.min(1, (root.db + 60) / 60)); color: root.db > -3 ? O.hot : root.db > -12 ? O.warm : O.acc }
}
