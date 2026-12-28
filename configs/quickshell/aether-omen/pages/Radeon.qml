import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    Hero { width: root.width - 10; view: "cpu"; title: "Radeon 780M"; note: "Part of the processor, runs the screen"; value: D.amd.util ?? null
        facts: [["Clock", O.n(D.amd.core, 0) + " MHz"], ["Memory clock", O.n(D.amd.mem, 0) + " MHz"], ["Video unit", O.n(D.amd.video, 0) + " %"], ["Temperature", O.n(D.amd.temp, 0) + " °C"], ["Voltage", O.n(D.amd.volt, 2) + " V"], ["Power", "Only with the processor"]] }
    Panel { width: root.width - 10; height: 236; title: "Load"; Graph { width: parent.width; height: parent.height; facts: true; to: 100; unit: " %"; lines: [["amd", "Radeon", O.acc]] } }
    Flows {
        Panel { width: root.part(2); height: 210; title: "Clock"; Graph { width: parent.width; height: parent.height; facts: true; least: 800; unit: ""; lines: [["amdClock", "MHz", O.acc]] } }
        Panel { width: root.part(2); height: 210; title: "Temperature"; Graph { width: parent.width; height: parent.height; facts: true; from: 30; to: 110; unit: "°"; lines: [["amdTemp", "Radeon", O.warm]] } }
        Panel { width: root.part(2); height: 210; title: "Memory"; aside: "It has none of its own"; Column { width: parent.width; spacing: 6; Fact { name: "Set aside for it"; value: O.gib(D.amd.used) + " of " + O.gib(D.amd.total) + " GiB" } Meter { width: parent.width; value: (D.amd.used ?? 0) / (D.amd.total || 1) } Fact { name: "Borrowed from the system"; value: O.gib(D.amd.shared) + " of at most " + O.gib(D.amd.sharedTotal) + " GiB" } Meter { width: parent.width; value: (D.amd.shared ?? 0) / (D.amd.sharedTotal || 1); color: O.steel } P { text: "Both are ordinary system memory." } } }
        Panel { width: root.part(2); height: 210; title: "Set-aside memory in use"; Graph { width: parent.width; height: parent.height; facts: true; least: 256; unit: ""; lines: [["amdMem", "MiB", O.ice]] } } }
}
