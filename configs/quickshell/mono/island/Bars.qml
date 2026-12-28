import QtQuick
import Quickshell.Services.Pipewire
import qs.components
import qs.services

// Moves with the real loudness of what is playing. PipeWire gives one level, not a spectrum, so each bar follows it at
// a pace of its own. Still while paused, while nobody can see it, and while the processor is overloaded; on battery calmer.
Row {
    id: root
    property bool seen: true
    property int tall: 16
    property color color: Tint.ice
    readonly property bool runs: seen && Island.playing && !Island.busy && !Island.still
    readonly property list<real> rise: [0.45, 0.8, 0.6, 0.35]
    readonly property list<real> fall: [0.12, 0.26, 0.17, 0.09]
    readonly property list<real> most: [0.72, 1, 0.86, 0.6]
    property var h: [0, 0, 0, 0]
    property real crest: 0.1 // the loudest lately: quiet music moves too
    spacing: 2.5; height: tall
    PwNodePeakMonitor { id: peak; node: Audio.sink; enabled: root.runs && Audio.sink !== null }
    Timer {
        interval: Theme.eco ? 110 : 55; repeat: true; running: root.runs
        onTriggered: {
            const p = peak.peak, slow = interval / 40; root.crest = Math.max(0.02, p, root.crest * (1 - 0.004 * slow));
            const v = Math.pow(Math.min(1, p / root.crest), 1.6);
            root.h = root.h.map((x, i) => { const go = v * root.most[i], k = Math.min(1, (go > x ? root.rise[i] : root.fall[i]) * slow); return x + (go - x) * k; });
        }
    }
    onRunsChanged: if (!runs) h = [0, 0, 0, 0]
    Repeater {
        model: 4
        Rectangle { required property int index; width: 2.5; radius: 1.25; anchors.verticalCenter: parent.verticalCenter; height: 3 + (root.tall - 3) * root.h[index]; color: root.color; opacity: Island.playing ? 1 : 0.45; antialiasing: true }
    }
}
