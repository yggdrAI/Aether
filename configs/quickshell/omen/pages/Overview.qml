import QtQuick
import qs.core
import qs.ui
import qs.components
Page {
    id: root
    readonly property bool wide: width > 1000
    readonly property bool awake: D.nv.state === "active"
    readonly property var way: ({ cpu: ["performance", "cpu"], gpu: ["gpu"], memory: ["memory"], storage: ["storage"], battery: ["battery"], fan1: ["performance", "thermals"], fan2: ["performance", "thermals"] })
    Item {
        id: hero
        readonly property var marks: [["cpu", "Processor", O.n(D.cpu.temp, 0) + " °C, " + O.n(D.cpu.watts, 0) + " W"], ["gpu", "RTX 4060", root.awake ? O.n(D.nv.temp, 0) + " °C, " + O.n(D.nv.watts, 0) + " W" : "Asleep"], ["memory", "Memory", O.gib(D.mem.used) + " GiB"], ["storage", "Storage", O.bytes((D.disk.read ?? 0) + (D.disk.write ?? 0), true)], ["battery", "Battery", O.n(D.bat.percent, 0) + " %"], ["fan1", "Fan", O.n(D.fans[0], 0) + " rpm"], ["fan2", "Fan", O.n(D.fans[1], 0) + " rpm"]]
        width: root.width - 10; height: Math.max(400, Math.min(560, root.height - 190))
        Board { id: board; anchors { fill: parent; leftMargin: root.wide ? 40 : 0; rightMargin: root.wide ? 40 : 0 } shiftY: 0.1; pick: true; beam: D.busy !== null; onChosen: p => { const g = root.way[p]; if (g) Nav.go(g[0], g[1]); }
            Repeater { model: 7; Tag { required property int index; readonly property var d: hero.marks[index]; of: board; part: d[0]; name: d[1]; value: d[2]; on: board.over === d[0] } } }
        component Big: Column { id: bg; property string name; property var v; property string word: ""; property string line; property string state_; property color tone: O.dim; property bool end: false; spacing: 0; width: 260
            T { anchors.right: bg.end ? parent.right : undefined; text: bg.name; color: O.dim }
            Num { visible: bg.word === ""; anchors.right: bg.end ? parent.right : undefined; value: bg.v; unit: "%"; size: 84 }
            T { visible: bg.word !== ""; anchors.right: bg.end ? parent.right : undefined; height: 102; text: bg.word; color: O.dim; font { family: O.display; pixelSize: 48; weight: Font.Light } }
            T { anchors.right: bg.end ? parent.right : undefined; text: bg.line; font.pixelSize: 14 }
            T { anchors.right: bg.end ? parent.right : undefined; height: 24; text: bg.state_; color: bg.tone; font.pixelSize: 12 } }
        Big { x: 4; y: 8; name: "Processor"; v: D.cpu.util ?? null; line: O.n(D.cpu.temp, 0) + " °C   " + O.n(D.cpu.watts, 0) + " W   " + O.n((D.cpu.avg ?? 0) / 1000, 1) + " GHz"; state_: D.cpu.hot ? "At its heat limit" : D.cpu.capped ? "At its power limit" : ""; tone: D.cpu.hot ? O.hot : O.warm; TapHandler { onTapped: Nav.go("performance", "cpu") } }
        Big { x: parent.width - width - 4; y: 8; end: true; name: (D.caps.gpu || "RTX").replace("NVIDIA GeForce ", "").replace(" Laptop GPU", ""); v: D.nv.util ?? null; word: root.awake ? "" : ({ asleep: "Asleep", resting: "Resting" })[D.nv.state] ?? "–"; line: root.awake ? O.n(D.nv.temp, 0) + " °C   " + O.n(D.nv.watts, 0) + " W   " + O.gib(D.nv.used) + " GiB" : "Uses next to no power"; state_: D.nv.hot ? "Slowed by heat" : D.nv.capped ? "At its power limit" : ""; tone: D.nv.hot ? O.hot : O.warm; TapHandler { onTapped: Nav.go("gpu") } }
    }
    readonly property var small: ["memory", "storage", "network", "battery", "fans", "radeon"].filter(w => (D.conf.widgets ?? []).includes(w))
    readonly property var large: ["load", "heat"].filter(w => (D.conf.widgets ?? []).includes(w))
    component Tile: Panel { id: t; property string big: ""; property string sub: ""; property real share: -1; property color tone: O.acc; property string line; property real most: 100; property string line2: ""; property string to
        width: root.part(root.small.length > 4 ? 3 : Math.max(1, root.small.length)); height: 146; link: true; onOpened: Nav.go(to)
        T { text: t.big; width: parent.width * 0.62; font { family: O.display; pixelSize: 25; weight: Font.Light; features: ({ "tnum": 1 }) } color: t.tone === O.acc ? O.ink : t.tone } T { y: 36; width: parent.width * 0.62; text: t.sub; color: O.dim; font.pixelSize: 11 }
        Graph { x: parent.width * 0.62; width: parent.width * 0.38; height: 52; bare: true; to: t.most; secs: Math.min(300, D.window); lines: t.line2 ? [[t.line, "", O.acc], [t.line2, "", O.steel]] : [[t.line, "", O.acc]] }
        Meter { visible: t.share >= 0; y: 72; width: parent.width; marks: D.detailed; value: t.share; color: t.tone } }
    Flows {
        visible: root.small.length > 0
        Repeater { model: root.small; Loader { id: l; required property string modelData; sourceComponent: ({ memory: wMem, storage: wDisk, network: wNet, battery: wBat, fans: wFan, radeon: wAmd })[modelData] } }
    }
    Component { id: wMem; Tile { title: "Memory"; icon: "memory_alt"; to: "memory"; big: O.gib(D.mem.used) + " GiB"; sub: "of " + O.gib(D.mem.total) + ", " + O.gib(D.mem.avail) + " available"; share: (D.mem.util ?? 0) / 100; tone: (D.mem.util ?? 0) > 92 ? O.warm : O.acc; line: "mem" } }
    Component { id: wDisk; Tile { title: "Storage"; icon: "hard_drive"; to: "storage"; aside: O.n(D.disk.temp, 0) + " °C"; asideColor: O.heat(D.disk.temp, D.conf.ssdMax ?? 75); big: O.bytes((D.disk.read ?? 0) + (D.disk.write ?? 0), true); sub: "R " + O.bytes(D.disk.read, true) + "  W " + O.bytes(D.disk.write, true); share: (D.disk.busy ?? 0) / 100; line: "read"; line2: "write"; most: 0 } }
    Component { id: wNet; Tile { title: "Network"; icon: "wifi"; to: "network"; aside: D.slow.wifi?.ssid ?? ""; big: O.bytes(D.net.down, true); sub: "Up " + O.bytes(D.net.up, true) + ", router " + O.n(D.net.ping, 0) + " ms"; line: "down"; line2: "up"; most: 0 } }
    Component { id: wBat; Tile { title: "Battery"; icon: "battery_charging_full"; to: "battery"; aside: D.bat.status ?? ""; big: O.n(D.bat.percent, 0) + " %"; sub: Math.abs(D.bat.watts ?? 0) > 0.05 ? O.n(Math.abs(D.bat.watts), 1) + " W " + (D.bat.watts < 0 ? "out" : "in") : "Holds " + O.n(D.bat.health, 0) + " % of new"; share: (D.bat.percent ?? 0) / 100; tone: !D.bat.plugged && D.bat.percent < 15 ? O.hot : O.acc; line: "battery" } }
    Component { id: wFan; Tile { title: "Fans"; icon: "mode_fan"; to: "thermals"; aside: ({ auto: "Automatic", max: "Full speed", manual: "By hand" })[D.live?.fanMode] ?? ""; big: O.n(D.fans[0], 0) + " rpm"; sub: "Second fan " + O.n(D.fans[1], 0) + " rpm"; line: "fan1"; line2: "fan2"; most: 6000 } }
    Component { id: wAmd; Tile { title: "Radeon"; icon: "display_settings"; to: "radeon"; aside: O.n(D.amd.temp, 0) + " °C"; big: O.n(D.amd.util, 0) + " %"; sub: O.n(D.amd.core, 0) + " MHz, drives the screen"; share: (D.amd.util ?? 0) / 100; line: "amd" } }
    Flows { visible: root.large.length > 0
        Panel { visible: root.large.includes("load"); width: root.part(root.large.length); height: 214; title: "Load"; icon: "monitoring"; legend: load.lines; Graph { id: load; width: parent.width; height: parent.height; to: 100; unit: " %"; lines: [["cpu", "Processor", O.acc], ["nv", "RTX", O.ink]] } }
        Panel { visible: root.large.includes("heat"); width: root.part(root.large.length); height: 214; title: "Heat"; icon: "device_thermostat"; legend: heat.lines; Graph { id: heat; width: parent.width; height: parent.height; from: 30; to: 110; unit: "°"; limit: D.conf.cpuMax ?? 0; lines: [["cpuTemp", "Processor", O.acc], ["nvTemp", "RTX", O.ink]] } } }
}
