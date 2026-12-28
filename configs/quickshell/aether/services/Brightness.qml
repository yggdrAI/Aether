pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property int raw: 0
    property int max: 0
    property string path: ""
    readonly property bool available: max > 0
    property real value: 0
    signal changedByUser()
    property int pending: -1

    function set(v: real): void {
        value = Math.max(0.01, Math.min(1, v));
        pending = Math.round(value * 100);
        if (!writer.running) flush();
        changedByUser();
    }
    function step(d: real): void { set(Math.round((value + d) * 100) / 100); }
    function flush(): void { writer.command = ["brightnessctl", "-q", "-c", "backlight", "set", pending + "%"]; pending = -1; writer.running = true; }
    function refresh(): void { if (path) level.reload(); }

    // Coalesces slider drags: only the newest value is ever queued
    Process { id: writer; onExited: if (root.pending >= 0) root.flush() }
    Process {
        running: true
        command: ["sh", "-c", "d=$(ls -d /sys/class/backlight/* | head -n1); [ -n \"$d\" ] && echo $d $(cat $d/max_brightness)"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim().split(" "); if (p.length === 2) { root.max = parseInt(p[1]); root.path = p[0] + "/brightness"; } } }
    }
    FileView { id: level; path: root.path; onLoaded: if (root.max && !writer.running) root.value = parseInt(text()) / root.max }
}
