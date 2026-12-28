pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// VPN connections known to NetworkManager (OpenVPN, WireGuard and whatever else has a plugin)
Singleton {
    id: root
    property var list: []      // [{ name, uuid, type, on }]
    property string busy: ""   // uuid being switched
    property string note: ""
    property bool watching: false // while a panel shows it
    readonly property var active: list.filter(v => v.on)
    readonly property string summary: busy ? "Working…" : active.length ? active.map(v => v.name).join(", ") : list.length ? "Off" : "None set up"
    function refresh(): void { if (!read.running) read.running = true; else again.restart(); }
    function toggle(v: var): void { if (busy) return; note = ""; busy = v.uuid; act.command = ["nmcli", "-w", "25", "connection", v.on ? "down" : "up", "uuid", v.uuid]; act.running = true; }
    function quick(): void { const v = active[0] ?? (list.length === 1 ? list[0] : null); if (v) toggle(v); }
    function add(): void { if (!pick.running) pick.running = true; }
    onWatchingChanged: if (watching) { note = ""; refresh(); }
    Component.onCompleted: refresh()
    Timer { id: again; interval: 250; onTriggered: root.refresh() }
    Process {
        id: read
        environment: ({ LC_ALL: "C" })
        command: ["nmcli", "-t", "-f", "UUID,TYPE,STATE,NAME", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.list = text.split("\n").filter(l => l).map(l => { const p = l.split(":"); return { uuid: p[0], type: p[1], on: p[2] === "activated", name: p.slice(3).join(":").replace(/\\(.)/g, "$1") }; })
                .filter(v => v.type === "vpn" || v.type === "wireguard").sort((a, b) => a.name.localeCompare(b.name))
        }
    }
    Process { // tells about changes instead of being asked again and again
        running: root.watching; command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: again.restart() }
    }
    Process {
        id: act
        environment: ({ LC_ALL: "C" })
        stderr: StdioCollector { id: wrong }
        onExited: code => { root.busy = ""; if (code) root.note = wrong.text.trim().split("\n").pop().replace(/^Error: /, "") || "Could not switch it"; root.refresh(); }
    }
    Process {
        id: pick
        command: ["zenity", "--file-selection", "--title=Add a VPN", "--file-filter=VPN files (*.conf *.ovpn) | *.conf *.ovpn"]
        stdout: StdioCollector { onStreamFinished: { const f = text.trim(); if (!f) return; act.command = ["nmcli", "connection", "import", "type", f.endsWith(".ovpn") ? "openvpn" : "wireguard", "file", f]; root.busy = "import"; act.running = true; } }
    }
}
