import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    readonly property var m: D.mem
    readonly property real total: m.total ?? 1
    readonly property real cache: Math.max(0, (m.cache ?? 0) - (m.shmem ?? 0)) + (m.slab ?? 0)
    readonly property var parts: [["In use", Math.max(0, total - (m.free ?? 0) - (m.buffers ?? 0) - cache), O.acc], ["File cache", cache, O.ice], ["Buffers", m.buffers ?? 0, O.steel], ["Free", m.free ?? 0, O.ink_(0.12)]]
    Hero { width: root.width - 10; view: "memory"; title: "Memory"; note: (root.m.some ?? 0) > 5 ? "Programs are waiting for memory" : "No pressure"; noteColor: (root.m.some ?? 0) > 5 ? O.warm : O.dim; value: root.m.util ?? null
        facts: [["In use", O.gib(root.m.used) + " of " + O.gib(root.m.total) + " GiB"], ["Available", O.gib(root.m.avail) + " GiB"], ["File cache, given back at once", O.gib(root.cache) + " GiB"], ["Modules", (root.m.dimm ?? []).map(d => d.toFixed(0)).join(" and ") + " °C"]] }
    Panel { width: root.width - 10; height: 276; title: "In use"; aside: O.gib(root.m.used) + " GiB"
        Graph { width: parent.width; height: 140; to: 100; unit: " %"; lines: [["mem", "In use", O.acc]] }
        Row { id: map; y: 158; width: parent.width; height: 10; spacing: 3; Repeater { model: root.parts; Rectangle { required property var modelData; width: Math.max(1, (map.width - 9) * modelData[1] / root.total); height: 10; radius: 5; color: Qt.alpha(modelData[2], modelData[0] === "Free" ? 0.12 : 0.75) } } }
        Row { y: 182; spacing: 24; Repeater { model: root.parts; Row { id: p; required property var modelData; spacing: 7; Rectangle { y: 5; width: 7; height: 7; radius: 4; color: p.modelData[2] } T { text: p.modelData[0]; color: O.dim; font.pixelSize: 11 } M { text: O.gib(p.modelData[1]) + " GiB"; color: O.ink } } } } }
    Flows {
        Panel { width: root.part(3); height: 222; title: "Pressure"; aside: "Time spent waiting"; Column { width: parent.width; Fact { name: "Some programs, 10 s"; value: O.n(root.m.some, 1) + " %" } Fact { name: "Some programs, 1 min"; value: O.n(root.m.some60, 1) + " %" } Fact { name: "All of them, 10 s"; value: O.n(root.m.full, 1) + " %" } Fact { name: "For storage, 10 s"; value: O.n(root.m.ioSome, 1) + " %" } Fact { name: "Not yet written to disk"; value: O.mem(root.m.dirty) } Fact { name: "Shared"; value: O.mem(root.m.shmem) } } }
        Panel { width: root.part(3); height: 222; title: "Swap"; aside: "Compressed, in memory"; Column { width: parent.width; Fact { name: "In use"; value: O.gib(root.m.swapUsed) + " of " + O.gib(root.m.swapTotal) + " GiB" } Fact { name: "ZRAM holds"; value: O.mem(root.m.zData) } Fact { name: "And takes"; value: O.mem(root.m.zRam) } Fact { name: "Packed to"; value: root.m.zData > 0 ? "1 : " + (root.m.zData / root.m.zPacked).toFixed(1) : "–" } Fact { name: "Method"; value: root.m.zAlgo ?? "–" } Item { width: 1; height: 8 } Meter { width: parent.width; value: (root.m.swapUsed ?? 0) / (root.m.swapTotal || 1); color: O.steel } } }
        Panel { width: root.part(3); height: 222; title: "Modules"; Column { width: parent.width; spacing: 6; Repeater { model: root.m.dimm ?? []; Fact { required property var modelData; required property int index; name: "Module " + (index + 1); value: modelData.toFixed(1) + " °C"; color: O.heat(modelData, 85) } } Item { width: 1; height: 4 } Graph { width: parent.width; height: 62; bare: true; to: 0; least: 5; lines: [["memWait", "Waiting for memory", O.warm]] } M { text: "Waiting for memory, " + O.n(root.m.some, 1) + " %"; font.pixelSize: 10; color: O.faint } } } }
    Panel { width: root.width - 10; title: "Largest programs"; aside: "Shared memory counts for each of them"
        Column { width: parent.width; Repeater { model: [...(D.live?.top ?? [])].sort((a, b) => b.mem - a.mem).slice(0, 8); Item { required property var modelData; width: parent.width; height: 28; T { height: 28; width: 240; text: modelData.name + (modelData.count > 1 ? "  × " + modelData.count : "") } Meter { x: 250; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 360; value: modelData.mem / root.total } M { anchors.right: parent.right; height: 28; text: O.mem(modelData.mem); color: O.ink } MouseArea { anchors.fill: parent; onClicked: Nav.go("processes", "", modelData.name) } } } } }
}
