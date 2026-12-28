pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Keyboard backlight, if the kernel offers one (/sys/class/leds/*kbd_backlight)
Singleton {
    id: root
    property string name: ""
    property int max: 0
    property real value: 0
    readonly property bool available: max > 0
    function set(v: real): void { value = Math.round(Math.max(0, Math.min(1, v)) * max) / max; if (!writer.running) flush(); }
    function flush(): void { writer.sent = value; writer.command = ["brightnessctl", "-q", "-d", name, "set", String(Math.round(value * max))]; writer.running = true; }
    function refresh(): void { if (available) level.reload(); }
    Process { id: writer; property real sent; onExited: if (root.value !== sent) root.flush() }
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/leds/*kbd_backlight; do [ -e \"$d\" ] && echo \"${d##*/} $(cat \"$d/max_brightness\")\" && break; done"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim().split(" "); if (p.length === 2) { root.name = p[0]; root.max = parseInt(p[1]); } } }
    }
    FileView { id: level; path: root.available ? "/sys/class/leds/" + root.name + "/brightness" : ""; printErrors: false; onLoaded: if (!writer.running && root.max) root.value = parseInt(text()) / root.max }
}
