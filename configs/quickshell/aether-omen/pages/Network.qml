import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    readonly property real half: (width - 24) / 2
    readonly property var w: D.slow.wifi ?? ({})
    readonly property var main: (D.net.list ?? []).find(n => n.main) ?? ({})
    Panel { width: parent.width; height: 268; title: "Traffic"; icon: "swap_vert"; legend: g.lines;
        Column { width: 200; spacing: 6; Cap { text: "Down" } T { text: O.bytes(D.net.down, true); font { family: O.display; pixelSize: 28; weight: Font.Light } } Item { width: 1; height: 4 } Cap { text: "Up" } T { text: O.bytes(D.net.up, true); font { family: O.display; pixelSize: 28; weight: Font.Light } } }
        Graph { id: g; x: 230; width: parent.width - 230; height: parent.height; least: 1e5; lead: 62; show: v => O.bytes(v); lines: [["down", "Down", O.acc], ["up", "Up", O.steel]] } }
    Flows {
        Panel { width: root.part(2); height: 280; title: "Connection"; icon: "wifi"; aside: root.main.name ?? "Not connected"; Column { width: parent.width; Fact { name: "Network"; value: root.main.wifi ? root.w.ssid || "–" : root.main.name ? "Cable" : "–" } Fact { name: "Signal"; value: root.main.signal ? root.main.signal + " dBm, " + (root.main.signal > -55 ? "excellent" : root.main.signal > -67 ? "good" : root.main.signal > -75 ? "fair" : "weak") : "–"; color: (root.main.signal ?? 0) < -75 ? O.warm : O.ink } Fact { name: "Band"; value: root.w.freq ? (root.w.freq > 5900 ? "6 GHz" : root.w.freq > 4900 ? "5 GHz" : "2.4 GHz") : "–" } Fact { name: "Link speed"; value: root.main.speed ? root.main.speed + " Mbit/s" : root.w.rx ? O.n(root.w.rx, 0) + " down, " + O.n(root.w.tx, 0) + " up Mbit/s" : "–" } Fact { name: "Delay to " + (D.slow.pingTo ?? "router"); value: O.n(D.net.ping, 1) + " ms" } Fact { name: "Errors"; value: O.n(root.main.errors, 0) } } }
        Panel { width: root.part(2); height: 280; title: "Data used"; icon: "data_usage"; Column { width: parent.width; Fact { name: "Today, down"; value: O.bytes(D.net.dayDown) } Fact { name: "Today, up"; value: O.bytes(D.net.dayUp) } Repeater { model: D.net.list ?? []; Fact { required property var modelData; name: modelData.name + " since start"; value: modelData.up || modelData.rx > 0 ? O.bytes(modelData.rx) + " down, " + O.bytes(modelData.tx) + " up" : "Not connected" } } T { width: parent.width; height: 34; wrapMode: Text.Wrap; text: "Counted while the monitoring service runs."; color: O.faint; font.pixelSize: 11 } } } }
    Component.onCompleted: D.need("procs", true)
    Component.onDestruction: D.need("procs", false)
    Flows {
        Panel { width: root.part(2); height: 262; title: "Interfaces"; icon: "lan"; Flickable { width: parent.width; height: parent.height; contentHeight: il.height; clip: true; Column { id: il; width: parent.width; spacing: 8; Repeater { model: D.net.list ?? []; Column { id: ni; required property var modelData; readonly property var ad: D.slow.addresses?.[modelData.name] ?? []; width: parent.width; Fact { name: ni.modelData.name + (ni.modelData.wifi ? ", Wi-Fi" : ", cable"); value: ni.modelData.up ? "Connected" : ni.modelData.state || "Down"; color: ni.modelData.up ? O.acc : O.faint } M { width: parent.width; height: 18; text: ni.modelData.mac; color: O.faint } Repeater { model: ni.ad; M { required property string modelData; width: ni.width; height: 18; text: modelData; color: O.ink } } } } } } }
        Panel { width: root.part(2); height: 262; title: "By program"; icon: "lists"; aside: "TCP, your own programs"
            readonly property var list: { D.procRev; const by = {}; for (const r of D.procs.rows) { const n = (r[16] ?? 0) + (r[17] ?? 0); if (n > 0) { const e = by[r[2]] ?? [r[2], 0, 0]; e[1] += r[16]; e[2] += r[17]; by[r[2]] = e; } } return Object.values(by).sort((a, b) => b[1] + b[2] - a[1] - a[2]).slice(0, 6); }
            Column { width: parent.width; Repeater { model: parent.parent.parent.list; Item { required property var modelData; width: parent.width; height: 26; T { height: 26; width: parent.width * 0.45; text: modelData[0]; font.pixelSize: 12 } M { anchors.right: parent.right; height: 26; text: "↓ " + O.bytes(modelData[1], true) + "   ↑ " + O.bytes(modelData[2], true); color: O.ink } } } }
            P { anchors.bottom: parent.bottom; font.pixelSize: 11; color: O.faint; text: "From the kernel's counters for each connection. Video calls and some streaming use UDP, which Linux does not count by program for normal users, so the sum can be lower than the traffic above." } } }
}
