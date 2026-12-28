import QtQuick
import qs.core
import qs.ui
import qs.components
Item {
    id: root
    readonly property string tab: Nav.part || "scan"
    property var items: []
    property real progress: -1
    property string group: ""
    property var past: []
    property real when: 0
    property string mode: "quick"
    property string filter: ""
    readonly property var modes: [["quick", "Quick"], ["full", "Everything"], ["cpu", "Processor"], ["gpu", "Graphics"], ["thermal", "Heat"], ["storage", "Storage"], ["battery", "Battery"], ["memory", "Memory"], ["driver", "Drivers"], ["services", "Services"], ["performance", "Speed"], ["gaming", "Gaming"]]
    readonly property var order: ["critical", "warning", "info", "unverified", "unsupported", "healthy"]
    readonly property var words: ({ healthy: "Healthy", info: "For information", warning: "Warning", critical: "Critical", unsupported: "Not supported", unverified: "Could not be checked" })
    readonly property var icons: ({ healthy: "check_circle", info: "info", warning: "warning", critical: "error", unsupported: "do_not_disturb_on", unverified: "help" })
    function load(): void { D.ask({ do: "diaglast" }, d => { if (d && root.progress < 0) { root.items = d.items ?? []; root.past = d.past ?? []; root.when = d.t; root.mode = d.mode; } }); }
    function scan(m: string): void { mode = m; items = []; filter = ""; progress = 0; group = ""; D.ask({ do: "diag", mode: m }, (d, e) => { if (e) { root.progress = -1; root.load(); } }); }
    Component.onCompleted: { D.need("diag", true); load(); }
    Component.onDestruction: D.need("diag", false)
    Connections { target: D; function onEvent(m) { if (m.type !== "diag") return; root.progress = m.progress; if (m.group) root.group = m.group; if (m.item) root.items = [...root.items, m.item]; if (m.end) { root.progress = -1; if (m.stopped) D.say("Scan stopped"); later.restart(); } } }
    Timer { id: later; interval: 300; onTriggered: root.load() }
    Pick { id: tabs; options: [["scan", "Scans"], ["sensors", "Sensors"], ["hardware", "This laptop"], ["events", "History"]]; value: root.tab; onPicked: v => Nav.part = v }
    Loader { y: 42; width: parent.width; height: parent.height - 42; sourceComponent: ({ scan: scans, sensors: sensors, hardware: hard, events: events })[root.tab] ?? scans }
    Component { id: hard; Hardware {} }
    Component { id: scans; Page {
        Item { width: parent.width - 10; height: root.progress >= 0 ? 300 : 0; visible: height > 1; clip: true; Behavior on height { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutCubic } }
            Board { width: parent.width; height: 300; holo: 1; beam: D.conf.scan ?? true; lift: 0.3; sel: { const g = root.group.toLowerCase(); return /proc|cpu/.test(g) ? "cpu" : /graph|gpu|driver|rtx/.test(g) ? "gpu" : /mem/.test(g) ? "memory" : /stor|ssd|disk/.test(g) ? "storage" : /bat/.test(g) ? "battery" : /heat|therm|fan|cool/.test(g) ? "fan1" : ""; } } }
        Panel { width: parent.width; title: "Scan"; icon: "radar"; lit: root.progress >= 0; aside: root.progress >= 0 ? "" : root.when ? "Last: " + root.modes.find(m => m[0] === root.mode)?.[1] + ", " + O.when(root.when) : "Not yet run"
            Column { width: parent.width; spacing: 12
                Flow { width: parent.width; spacing: 8; Repeater { model: root.modes; Btn { required property var modelData; text: modelData[1]; enabled: root.progress < 0; onClicked: root.scan(modelData[0]) } } Btn { visible: root.progress >= 0; text: "Stop"; icon: "stop"; danger: true; onClicked: D.send({ do: "diagstop" }) } }
                Column { visible: root.progress >= 0; width: parent.width; spacing: 8; Meter { width: parent.width; value: root.progress; marks: true } M { topPadding: 6; text: Math.round(root.progress * 100) + " %  " + root.group } }
                Row { spacing: 8; Repeater { model: root.order; Rectangle { id: k; required property string modelData; readonly property int n: root.items.filter(i => i.state === modelData).length; visible: n > 0; width: kr.width + 22; height: 28; radius: 14; color: root.filter === modelData ? Qt.alpha(O.state(modelData), 0.16) : O.ink_(0.04); Row { id: kr; x: 11; height: 28; spacing: 7; M { height: 28; text: k.n; color: O.state(k.modelData); font.pixelSize: 13 } T { height: 28; text: root.words[k.modelData]; color: O.dim; font.pixelSize: 11 } } MouseArea { anchors.fill: parent; onClicked: root.filter = root.filter === k.modelData ? "" : k.modelData } } } }
                P { font.pixelSize: 11; color: O.faint; text: "Scans only look. They read sensors, SMART data, the kernel's messages and the state of services; nothing is changed or repaired by itself." } } }
        Repeater { model: root.items.filter(i => !root.filter || i.state === root.filter).sort((a, b) => root.order.indexOf(a.state) - root.order.indexOf(b.state))
            Rectangle { id: r; required property var modelData; property bool open: ["critical", "warning"].includes(modelData.state); width: parent.width; height: 42 + (open ? det.height + 14 : 0); radius: 10; color: O.ink_(0.03); clip: true
                Icon { x: 14; height: 42; name: root.icons[r.modelData.state]; size: 18; color: O.state(r.modelData.state) } T { x: 44; height: 42; width: parent.width * 0.36; text: r.modelData.title } M { x: parent.width * 0.42; height: 42; width: parent.width * 0.58 - 150; text: r.modelData.saw; color: O.ink } T { anchors { right: parent.right; rightMargin: 14 } height: 42; text: root.words[r.modelData.state]; color: O.state(r.modelData.state); font.pixelSize: 11 }
                MouseArea { width: parent.width; height: 42; onClicked: r.open = !r.open }
                Column { id: det; x: 44; y: 40; width: parent.width - 64; spacing: 3; visible: r.open
                    component L: Row { property string n; property string v; visible: !!v; width: parent.width; T { width: 110; height: 20; text: parent.n; color: O.faint; font.pixelSize: 11 } P { width: parent.width - 110; text: parent.v; color: O.ink } }
                    L { n: "Seen"; v: r.modelData.saw } L { n: "What it means"; v: r.modelData.why } L { n: "Likely cause"; v: r.modelData.cause } L { n: "What to do"; v: r.modelData.act } L { n: "Risk of that"; v: r.modelData.act ? r.modelData.risk + (r.modelData.admin ? ", needs your password" : "") : "" } L { n: "Checked"; v: O.when(r.modelData.t) }
                    Btn { visible: !!r.modelData.page; text: "Show the readings"; onClicked: Nav.go(r.modelData.page) } } } }
        Panel { width: parent.width; visible: root.past.length > 1; title: "Earlier scans"; Column { width: parent.width; Repeater { model: root.past.slice(0, 8); Fact { required property var modelData; name: O.when(modelData.t) + "   " + (root.modes.find(m => m[0] === modelData.mode)?.[1] ?? modelData.mode); value: modelData.checks + " checks, " + modelData.warnings + " warnings, " + modelData.critical + " critical" } } } }
    } }
    // Where every figure comes from and how fresh it is
    Component { id: sensors; Item {
        readonly property var a: D.nv.state === "active"
        readonly property var rows: [["Processor load", O.n(D.cpu.util, 1) + " %", "/proc/stat", "cpu"], ["Processor temperature", O.n(D.cpu.temp, 1) + " °C", "k10temp, hwmon", "cpu"], ["Temperature of every core", (D.cpu.heat ?? []).map(h => O.n(h, 0)).join(" ") + " °C", "amdgpu gpu_metrics", "cpu"], ["Chip power", O.n(D.cpu.watts, 1) + " W", "amdgpu gpu_metrics (whole chip)", "cpu"], ["Clock of every thread", O.n(D.cpu.avg, 0) + " MHz mean", "cpufreq", "cpu"], ["Waiting for a core", O.n(D.mem.cpuSome, 2) + " %", "/proc/pressure/cpu", "cpu"], ["RTX load, clocks, heat, power", a ? O.n(D.nv.util, 0) + " %, " + O.n(D.nv.temp, 0) + " °C, " + O.n(D.nv.watts, 1) + " W" : "– " + D.nv.state, "NVML", "nv"], ["RTX memory", O.mem(D.nv.used), "NVML", "nv"], ["RTX encoder, decoder", O.n(D.nv.enc, 0) + " %, " + O.n(D.nv.dec, 0) + " %", "NVML", "nv"], ["Radeon load, clock", O.n(D.amd.util, 0) + " %, " + O.n(D.amd.core, 0) + " MHz", "amdgpu sysfs", "amd"], ["Radeon temperature", O.n(D.amd.temp, 0) + " °C", "amdgpu hwmon", "amd"], ["Memory", O.mem(D.mem.used), "/proc/meminfo", "mem"], ["Memory modules", (D.mem.dimm ?? []).map(d => d.toFixed(1)).join(", ") + " °C", "spd5118, hwmon", "mem"], ["Storage traffic", "R " + O.bytes(D.disk.read, true) + ", W " + O.bytes(D.disk.write, true), "/sys/block stat", "disk"], ["SSD temperature", O.n(D.disk.temp, 1) + " °C", "nvme hwmon", "disk"], ["SSD health", D.slow.smart ? D.slow.smart.used + " % worn" : "–", "UDisks (SMART)", "slow"], ["Network traffic", "↓ " + O.bytes(D.net.down, true) + ", ↑ " + O.bytes(D.net.up, true), "/sys/class/net", "net"], ["Delay to the router", O.n(D.net.ping, 1) + " ms", "ICMP echo", "ping"], ["Battery", O.n(D.bat.percent, 0) + " %, " + O.n(D.bat.watts, 1) + " W", "power_supply sysfs", "bat"], ["Fans", O.n(D.fans[0], 0) + ", " + O.n(D.fans[1], 0) + " rpm", "hp-wmi hwmon", "fans"], ["Frame rate", D.play?.fps ? O.n(D.play.fps, 1) + " fps" : "– no game", "MangoHud, every frame", "play"], ["Work of each process", D.live?.top?.length ? "listed" : "–", "/proc, DRM fdinfo, NVML, sock_diag", "cpu"]].map(r => { const t = r[3] === "slow" ? D.slow.t : r[3] === "play" ? (D.play?.fps ? D.live?.t : null) : D.live?.seen?.[r[3]]; const old = t ? Math.max(0, (D.live?.t ?? t) - t) : null; const none = r[1].startsWith("–"); return { id: r[0], name: r[0], value: none ? "–" : r[1], source: r[2], age: none || old === null ? "–" : old < 1.5 ? "live" : Math.round(old) + " s ago", state: none ? (r[3] === "nv" && !a ? "asleep" : "no reading") : old !== null && old > 60 ? "old" : "live" }; })
        Table { width: parent.width - 10; height: parent.height - 14; rows: parent.rows; cols: [{ k: "name", name: "Reading", left: true, show: r => r.name }, { k: "value", name: "Now", w: 260, show: r => r.value, tone: r => r.value === "–" ? O.faint : O.ink }, { k: "source", name: "From", w: 270, show: r => r.source }, { k: "age", name: "Read", w: 90, show: r => r.age, tone: r => r.age === "live" ? O.acc : O.dim }, { k: "state", name: "State", w: 100, show: r => r.state, tone: r => r.state === "live" ? O.acc : O.faint }] } } }
    Component { id: events; Item { id: ev; property var list: []; Component.onCompleted: D.ask({ do: "events" }, d => ev.list = (d ?? []).map((e, i) => Object.assign({ id: i }, e)))
        Table { width: parent.width - 10; height: parent.height - 14; rows: ev.list; empty: "Nothing has happened since the service started"; cols: [{ k: "text", name: "What happened", left: true, show: r => r.text }, { k: "kind", name: "Kind", w: 120, show: r => r.kind }, { k: "t", name: "When", w: 150, show: r => O.when(r.t) }] } } }
}
