pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Live readings for the small cards. They come from the Aether Omen service, which already measures;
// nothing is asked for while no card is on screen. Without that service the shell's own Stats step in.
Singleton {
    id: root
    property var watchers: []
    readonly property bool wanted: watchers.length > 0
    function watch(who: var, on: bool): void { const rest = watchers.filter(w => w !== who); watchers = on ? [...rest, who] : rest; }
    property var live: null
    readonly property bool omen: live !== null
    readonly property var nv: live?.nv ?? null
    readonly property bool rtx: omen ? nv?.state === "active" && nv.util !== undefined : Stats.dgpuAwake
    readonly property real gib: 1073741824
    function num(v: var): var { return typeof v === "number" ? v : null; }
    readonly property var cpu: omen ? num(live.cpu?.util) : Stats.cpu * 100
    readonly property var cpuTemp: omen ? num(live.cpu?.temp) : null
    readonly property var gpu: rtx ? omen ? num(nv.util) : Stats.dgpu : null
    readonly property var gpuTemp: rtx ? omen ? num(nv.temp) : Stats.dgpuTemp : null
    readonly property var igpu: omen ? num(live.amd?.util) : Stats.igpu
    readonly property var igpuTemp: omen ? num(live.amd?.temp) : Stats.igpuTemp
    readonly property var ram: omen ? num(live.mem?.util) : Stats.ram * 100
    readonly property var ramUsed: omen ? num(live.mem?.used) / gib : Stats.ramUsedGiB
    readonly property var vram: rtx && omen && nv.total ? 100 * nv.used / nv.total : null
    readonly property var vramUsed: rtx && omen ? nv.used / gib : null
    readonly property var down: num(live?.net?.down)
    readonly property var up: num(live?.net?.up)
    function rate(v: var): string { return v === null ? "–" : v < 1000 ? "0 KB/s" : v < 1e6 ? Math.round(v / 1e3) + " KB/s" : (v / 1e6).toFixed(1) + " MB/s"; }

    onWantedChanged: { if (wanted) { sock.connected = true; late.restart(); } else { sock.connected = false; late.stop(); again.stop(); live = null; Stats.watch(root, false); } }
    Timer { id: late; interval: 1500; onTriggered: if (!root.live) Stats.watch(root, true) }
    Timer { id: again; interval: 4000; onTriggered: if (root.wanted) { sock.connected = false; sock.connected = true; } }
    Socket {
        id: sock
        path: (Quickshell.env("AETHER_OMEN_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-omen.sock"
        onConnectedChanged: { if (connected) { write('{"do":"watch"}\n'); flush(); } else if (root.wanted) { root.live = null; late.restart(); again.restart(); } }
        onError: if (root.wanted) again.restart()
        parser: SplitParser { onRead: line => { if (!line.startsWith('{"type":"live"') && !line.includes('"type":"live"')) return; try { root.live = JSON.parse(line); Stats.watch(root, false); } catch (e) {} } }
    }
}
