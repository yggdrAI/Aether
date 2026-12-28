import QtQuick
import qs.core
import qs.ui
import qs.components
// Every device on the left with its line, all about it on the right
Item {
    id: root
    readonly property string part: Nav.part || "cpu"
    readonly property bool slim: width < 860
    readonly property var devs: [["cpu", "CPU", O.n(D.cpu.util, 0) + " %", O.n((D.cpu.avg ?? 0) / 1000, 2) + " GHz, " + O.n(D.cpu.temp, 0) + " °C", "cpu", 100], ["memory", "Memory", O.gib(D.mem.used) + " / " + O.gib(D.mem.total) + " GiB", O.n(D.mem.util, 0) + " %", "mem", 100], ["amd", "GPU 0  Radeon", O.n(D.amd.util, 0) + " %", O.n(D.amd.core, 0) + " MHz, " + O.n(D.amd.temp, 0) + " °C", "amd", 100], ["nv", "GPU 1  RTX 4060", D.nv.state === "active" ? O.n(D.nv.util, 0) + " %" : D.nv.state ?? "–", D.nv.state === "active" ? O.n(D.nv.watts, 0) + " W, " + O.n(D.nv.temp, 0) + " °C" : "not woken", "nv", 100], ["disk", "Disk 0  NVMe", O.n(D.disk.busy, 0) + " %", "R " + O.bytes(D.disk.read, true) + "  W " + O.bytes(D.disk.write, true), "busy", 100], ["net", "Network", O.bytes(D.net.down, true), "Up " + O.bytes(D.net.up, true), "down", 0], ["battery", "Battery", O.n(D.bat.percent, 0) + " %", D.bat.status ?? "–", "battery", 100], ["thermals", "Thermals", O.n(Math.max(D.cpu.temp ?? 0, D.nv.temp ?? 0), 0) + " °C", "Fans " + O.n(D.fans[0], 0) + " rpm", "cpuTemp", 110]]
    Column { width: root.slim ? 120 : 236; spacing: 6
        Repeater { model: root.devs.length; Rectangle { id: e; required property int index; property var d: ['', '', '', '', 'cpu', 100]; Binding on d { value: root.devs[e.index] } readonly property bool on: d[0] === root.part; width: parent.width; height: 70; radius: 18; color: on ? O.ink_(0.1) : m.containsMouse ? O.ink_(0.05) : "transparent"; Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
            Graph { visible: !root.slim; x: 10; y: 14; width: 66; height: 42; bare: true; secs: 60; to: e.d[5]; least: 1e5; lines: [[e.d[4], "", O.acc]] }
            Column { x: root.slim ? 10 : 88; y: 9; width: parent.width - x - 8; T { width: parent.width; text: e.d[1]; font { pixelSize: 12; weight: Font.DemiBold } color: O.ink } M { width: parent.width; height: 18; text: e.d[2]; color: O.ink } M { width: parent.width; text: e.d[3]; font.pixelSize: 10 } }
            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.part = e.d[0] } } } }
    Loader { x: root.slim ? 134 : 250; width: parent.width - x; height: parent.height; source: (({ cpu: "Processor", memory: "Memory", amd: "Radeon", nv: "GpuLab", disk: "Storage", net: "Network", battery: "Battery", thermals: "Thermals" })[root.part] ?? "Processor") + ".qml" }
}
