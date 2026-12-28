pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU, RAM and GPU readings. The RTX 4060 is only queried when it is already
// awake, and rarely enough that a query cannot stop it going back to sleep.
Singleton {
    id: root
    property real cpu: 0
    property real ram: 0
    property real ramUsedGiB: 0
    property int igpu: 0
    property int igpuTemp: 0
    property bool dgpuAwake: false
    property int dgpu: 0
    property int dgpuTemp: 0

    readonly property string igpuPath: "/sys/bus/pci/devices/0000:05:00.0"
    readonly property string dgpuPath: "/sys/bus/pci/devices/0000:01:00.0"
    property string tempPath: ""
    property var lastCpu: null

    // One reading as soon as it wakes, then only every 45s
    onDgpuAwakeChanged: if (dgpuAwake && !nvidia.running) nvidia.running = true

    // Nothing is measured unless a bar is showing the numbers
    property var watchers: []
    readonly property bool active: watchers.length > 0
    function watch(who: var, on: bool): void { const rest = watchers.filter(w => w !== who); watchers = on ? [...rest, who] : rest; }

    function sample(): void {
        statFile.reload(); memFile.reload(); busyFile.reload(); powerFile.reload();
        if (tempPath) tempFile.reload();
    }

    Timer { interval: 3000; running: root.active; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }
    Timer {
        interval: 45000; running: root.active; repeat: true; triggeredOnStart: true
        onTriggered: if (root.dgpuAwake && !nvidia.running) nvidia.running = true
    }

    FileView {
        id: statFile; path: "/proc/stat"
        onLoaded: {
            const v = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
            const total = v.reduce((a, b) => a + b, 0), idle = v[3] + v[4], p = root.lastCpu;
            if (p && total > p.total) root.cpu = 1 - (idle - p.idle) / (total - p.total);
            root.lastCpu = { total, idle };
        }
    }
    FileView {
        id: memFile; path: "/proc/meminfo"
        onLoaded: {
            const get = k => Number(text().match(new RegExp(k + ":\\s+(\\d+)"))?.[1] ?? 0);
            const total = get("MemTotal"), used = total - get("MemAvailable");
            if (total) { root.ram = used / total; root.ramUsedGiB = used / 1048576; }
        }
    }
    FileView { id: busyFile; path: root.igpuPath + "/gpu_busy_percent"; onLoaded: root.igpu = parseInt(text()) || 0 }
    FileView { id: tempFile; path: root.tempPath; onLoaded: root.igpuTemp = Math.round((parseInt(text()) || 0) / 1000) }
    FileView { id: powerFile; path: root.dgpuPath + "/power/runtime_status"; onLoaded: root.dgpuAwake = text().trim() === "active" }

    // hwmon numbering changes between boots, so resolve it once at startup
    Process {
        running: true
        command: ["sh", "-c", "ls " + root.igpuPath + "/hwmon/hwmon*/temp1_input | head -n1"]
        stdout: StdioCollector { onStreamFinished: root.tempPath = text.trim() }
    }
    Process {
        id: nvidia
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = text.split(",").map(s => parseInt(s));
                if (v.length === 2 && !v.some(isNaN)) { root.dgpu = v[0]; root.dgpuTemp = v[1]; }
            }
        }
    }
}
