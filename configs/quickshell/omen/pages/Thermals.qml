import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    readonly property real half: (width - 24) / 2
    readonly property real q: root.part(4)
    readonly property var hottest: Math.max(D.cpu.temp ?? 0, D.nv.temp ?? 0) || null
    Hero { width: root.width - 10; view: "cooling"; sel: "fan1"; title: "Thermals"; note: ({ auto: "Fans run by the laptop", max: "Fans at full speed", manual: "Fans set by hand" })[D.live?.fanMode] ?? "–"; value: root.hottest; unit: "°C"; color: O.heat(root.hottest, D.conf.cpuMax ?? 98); facts: [["Processor", O.n(D.cpu.temp, 0) + " °C"], ["RTX", D.nv.state === "active" ? O.n(D.nv.temp, 0) + " °C" : "Asleep"], ["SSD", O.n(D.disk.temp, 0) + " °C"], ["Fan, processor side", O.n(D.fans[0], 0) + " rpm"], ["Fan, graphics side", O.n(D.fans[1], 0) + " rpm"]] }
    component Spot: Panel { id: sp; property var t: null; property real lim: 100; width: root.q; height: 150; aside: t === null || t === undefined ? "No reading" : t >= lim ? "Too hot" : t >= lim - 10 ? "Close to limit" : t >= 60 ? "Warm" : "Cool"; asideColor: O.heat(t, lim); alarm: (t ?? 0) >= lim
        Num { value: sp.t; unit: "°C"; size: 40; color: O.heat(sp.t, sp.lim) } Meter { y: 62; width: parent.width; value: (sp.t ?? 0) / sp.lim; color: O.heat(sp.t, sp.lim) } }
    Flows {
        Spot { title: "Processor"; t: D.cpu.temp; lim: D.conf.cpuMax ?? 98 }
        Spot { title: "RTX"; t: D.nv.temp; lim: D.conf.nvMax ?? 85; aside: D.nv.state === "active" ? (t >= lim ? "Too hot" : t >= 60 ? "Warm" : "Cool") : "Asleep" }
        Spot { title: "Radeon"; t: D.amd.temp; lim: 100 }
        Spot { title: "SSD"; t: D.disk.temp; lim: D.conf.ssdMax ?? 75 } }
    Panel { width: parent.width; height: 260; title: "Temperatures"; icon: "device_thermostat"; legend: g.lines; Graph { id: g; width: parent.width; height: parent.height; from: 30; to: 110; unit: "°"; lines: [["cpuTemp", "Processor", O.acc], ["nvTemp", "RTX", O.ink], ["ssdTemp", "SSD", Qt.rgba(0.85, 0.75, 0.62, 1)]] } }
    Flows {
        Panel { width: root.part(2); height: 318; title: "Fans"; icon: "mode_fan"; aside: ({ auto: "Run by the laptop", max: "Full speed", manual: "Set by hand" })[D.live?.fanMode] ?? "–"
            Row { spacing: 28; Repeater { model: ["Processor side", "Graphics side"]; Column { id: f; required property int index; required property string modelData; readonly property var rpm: D.fans[index] ?? null; spacing: 6; width: 150; Fan { width: 92; height: 92; rpm: f.rpm } Num { value: f.rpm; unit: "rpm"; size: 24 } T { text: "Fan " + (f.index + 1) + (f.rpm === 0 ? ", standing still" : ""); color: O.faint; font.pixelSize: 11 } } } }
            Row { y: 168; spacing: 8; Btn { text: "Automatic"; strong: D.live?.fanMode === "auto"; enabled: !!D.caps.fanHelper; onClicked: D.send({ do: "fans", mode: "auto" }) } Btn { text: "Full speed"; strong: D.live?.fanMode === "max"; enabled: !!D.caps.fanHelper; onClicked: D.send({ do: "fans", mode: "max" }) } }
            T { y: 206; width: parent.width; height: 48; wrapMode: Text.Wrap; elide: Text.ElideNone; verticalAlignment: Text.AlignTop; color: O.faint; font.pixelSize: 11; lineHeight: 1.25; text: D.caps.fanHelper ? "Changing the fans asks for your password. Automatic is right for nearly everything." : "Your laptop allows full speed, but only as administrator. To switch these buttons on, run ~/.local/share/obsidian-omen/install-fan-control.sh once." } }
        Panel { width: root.part(2); height: 318; title: "Fan speed"; legend: r.lines; Graph { id: r; width: parent.width; height: parent.height; least: 3000; lines: [["fan1", "Fan 1", O.acc], ["fan2", "Fan 2", O.steel]] } } }
    Panel { width: parent.width; title: "Warn me"; icon: "notifications"
        Column { width: parent.width; spacing: 8; Flip { key: "heat"; title: "When something gets too hot"; note: "One notification each time, again only after it has cooled down" } Row { id: d; width: parent.width; spacing: 30; readonly property real w: (width - 90) / 4; Item { width: d.w; height: 48; Dial { key: "cpuMax"; title: "Processor"; unit: " °C"; from: 60; to: 105 } } Item { width: d.w; height: 48; Dial { key: "nvMax"; title: "RTX"; unit: " °C"; from: 60; to: 95 } } Item { width: d.w; height: 48; Dial { key: "ssdMax"; title: "SSD"; unit: " °C"; from: 45; to: 83 } } Item { width: d.w; height: 48; Dial { key: "heatSeconds"; title: "After"; unit: " s"; from: 1; to: 120 } } } } }
}
