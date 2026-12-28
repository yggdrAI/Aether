import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    readonly property real half: (width - 24) / 2
    readonly property var s: D.slow.smart ?? ({})
    Hero { width: root.width - 10; view: "storage"; title: D.slow.smart?.model ?? "NVMe"; note: O.bytes(D.caps.diskSize) + (D.slow.smart ? ", " + (100 - D.slow.smart.used) + " % of its life left" : ""); value: D.disk.busy ?? null; unit: "% active"
        facts: [["Reading", O.bytes(D.disk.read, true)], ["Writing", O.bytes(D.disk.write, true)], ["Temperature", O.n(D.disk.temp, 0) + " °C", O.heat(D.disk.temp, D.conf.ssdMax ?? 75)], ["Operations, read and write", O.n(D.disk.riops, 0) + " and " + O.n(D.disk.wiops, 0) + " /s"]] }
    Panel { width: root.width - 10; height: 236; title: "Traffic"; legend: io.lines; Graph { id: io; width: parent.width; height: parent.height; least: 1e6; lead: 62; show: v => O.bytes(v); lines: [["read", "Reading", O.acc], ["write", "Writing", O.steel]] } }
    Flows {
        Panel { width: root.part(3); height: 200; title: "Active time"; Graph { width: parent.width; height: parent.height; facts: true; to: 100; unit: " %"; lines: [["busy", "Active", O.acc]] } }
        Panel { width: root.part(3); height: 200; title: "Operations a second"; legend: ops.lines; Graph { id: ops; width: parent.width; height: parent.height; least: 50; lines: [["riops", "Read", O.acc], ["wiops", "Write", O.steel]] } }
        Panel { width: root.part(3); height: 200; title: "Temperature"; Graph { width: parent.width; height: parent.height; facts: true; from: 20; to: 90; limit: D.conf.ssdMax ?? 75; unit: "°"; lines: [["ssdTemp", "SSD", O.warm]] } }
        Panel { id: health; width: root.part(2); height: 388; title: "Health"; icon: "ecg_heart"; readonly property bool known: root.s.used !== undefined && root.s.used !== null; readonly property bool bad: (root.s.warnings ?? []).length > 0 || (root.s.errors ?? 0) > 0; aside: !known ? "Not read yet" : bad ? "Needs attention" : "Healthy"; asideColor: bad ? O.hot : O.faint
            Row { spacing: 12; Num { value: health.known ? 100 - root.s.used : null; unit: "% of its life left"; size: 40 } }
            Column { y: 62; width: parent.width; Fact { name: "Model"; value: root.s.model ?? "–" } Fact { name: "Spare blocks"; value: O.n(root.s.spare, 0) + " % (warning below " + O.n(root.s.spareMin, 0) + " %)" } Fact { name: "Media errors"; value: O.n(root.s.errors, 0) } Fact { name: "Written in total"; value: O.bytes(root.s.written) } Fact { name: "Read in total"; value: O.bytes(root.s.read) } Fact { name: "Hours in use"; value: O.n(root.s.hours, 0) } Fact { name: "Power cycles"; value: O.n(root.s.cycles, 0) } Fact { name: "Sudden power losses"; value: O.n(root.s.unsafe, 0) } Fact { name: "Minutes too hot"; value: O.n(root.s.hotMinutes, 0) } Fact { name: "Last checked"; value: root.s.checked ? Qt.formatDateTime(new Date(root.s.checked * 1000), "d MMM, HH:mm") : "–" } } }
        Panel { width: root.part(2); height: 388; title: "Partitions"; icon: "pie_chart"; aside: "Only looked at, never mounted"
            Column { width: parent.width; spacing: 4; Repeater { model: (D.slow.volumes ?? []).filter(v => v.size > 2e8 && !/RE_tools/.test(v.label)); Item { id: v; required property var modelData; width: parent.width; height: 46; T { height: 24; text: (modelData.label || modelData.name).replace(/_/g, " ") } T { anchors.right: parent.right; height: 24; color: O.dim; font.pixelSize: 12; text: v.modelData.free !== null ? O.bytes(v.modelData.free) + " free of " + O.bytes(v.modelData.total) : (v.modelData.fs === "ntfs" ? "Windows, " : "") + O.bytes(v.modelData.size) } Meter { y: 30; width: parent.width; value: v.modelData.free !== null ? 1 - v.modelData.free / v.modelData.total : 0; opacity: v.modelData.free !== null ? 1 : 0.4 } } } } } }
}
