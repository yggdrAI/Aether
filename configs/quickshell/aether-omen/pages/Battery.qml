import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    readonly property real half: (width - 24) / 2
    readonly property var b: D.bat
    readonly property var trips: [...(D.live?.trip ? [D.live.trip] : []), ...(D.slow.trips ?? [])]
    readonly property real usual: { const p = (D.slow.trips ?? []).filter(t => t.secs > 600), s = p.reduce((a, t) => a + t.secs, 0); return s ? p.reduce((a, t) => a + t.watts * t.secs, 0) / s : 0; }
    readonly property bool out: b.status === "Discharging"
    // From the average of the last minutes, not from one reading
    readonly property real rate: { D.rev; const v = D.series("batWatts", 180).map(p => p[1]).filter(x => x !== null && (x < 0) === root.out && x !== 0); return v.length ? Math.abs(v.reduce((a, x) => a + x, 0) / v.length) : 0; }
    readonly property string remains: rate < 0.5 || !b.now ? "–" : out ? O.time(b.now / rate) : b.status === "Charging" ? O.time(Math.max(0, b.full - b.now) / rate) : "–"
    Hero { width: root.width - 10; view: "power"; title: "Battery"; note: ({ Charging: "Charging", Discharging: "On battery", Full: "Full", "Not charging": "Plugged in, not charging" })[root.b.status] ?? "–"; value: root.b.percent ?? null; color: root.out && (root.b.percent ?? 100) < 15 ? O.hot : O.ink
        facts: [[root.out ? "Lasts another" : "Full in", root.remains], [root.out ? "Drawing" : "Charging with", O.n(Math.abs(root.b.watts ?? 0), 1) + " W"], ["Voltage", O.n(root.b.volt, 2) + " V"], ["Holds", O.n(root.b.health, 0) + " % of what it held when new"]] }
    Panel { width: root.width - 10; height: 236; title: "Charge"; Graph { width: parent.width; height: parent.height; to: 100; unit: " %"; lines: [["battery", "Charge", O.acc]] } }
    Flows {
        Panel { width: root.part(2); height: 276; title: "Health"; icon: "ecg_heart"; aside: root.b.health ? (root.b.health > 80 ? "Good" : root.b.health > 60 ? "Worn" : "Worn out") : "–"
            Num { value: root.b.health ?? null; unit: "% of new"; size: 38; digits: 1 }
            Column { y: 58; width: parent.width; Fact { name: "Holds when full"; value: O.n(root.b.full, 1) + " Wh" } Fact { name: "Held when new"; value: O.n(root.b.design, 1) + " Wh" } Fact { name: "Holds now"; value: O.n(root.b.now, 1) + " Wh" } Fact { name: "Charge cycles"; value: root.b.cycles ?? "Not reported" } Fact { name: "Temperature"; value: root.b.temp ? O.n(root.b.temp, 0) + " °C" : "Not reported" } } }
        Panel { width: root.part(2); height: 276; title: "In and out"; icon: "bolt"; aside: "Above zero: charging"; Graph { width: parent.width; height: parent.height; from: -Math.max(30, top_); to: Math.max(30, top_); property real top_: { D.rev; return Math.ceil(D.series("batWatts", D.window).reduce((m, p) => Math.max(m, Math.abs(p[1] ?? 0)), 0) / 10) * 10; } unit: " W"; lines: [["batWatts", "Battery", O.acc]] } } }
    Panel { width: parent.width; visible: root.trips.length > 0; title: "Times on battery"; aside: root.usual > 0 ? "Usually " + root.usual.toFixed(1) + " W" : ""
        Column { width: parent.width; Repeater { model: Math.min(12, root.trips.length); Item { id: tr; required property int index; readonly property var r: root.trips[index]; width: parent.width; height: 34
            T { width: 190; height: 34; text: O.when(tr.r.start) + (tr.index === 0 && D.live?.trip ? "  now" : ""); font.pixelSize: 12 } T { x: 200; width: 120; height: 34; text: O.n(tr.r.from, 0) + " to " + O.n(tr.r.to, 0) + " %"; color: O.dim; font.pixelSize: 12 } T { x: 330; width: 110; height: 34; text: O.time(tr.r.secs / 3600); color: O.dim; font.pixelSize: 12 }
            T { x: 450; width: 110; height: 34; text: tr.r.watts.toFixed(1) + " W"; color: root.usual > 0 && tr.r.watts > root.usual * 1.3 ? O.warm : O.ink; font.pixelSize: 12 } T { x: 560; width: parent.width - x; height: 34; text: (tr.r.rtx > 60 ? "RTX awake " + O.time(tr.r.rtx / 3600) : "RTX asleep") + (tr.r.slept > 60 ? ", not measured " + O.time(tr.r.slept / 3600) : ""); color: O.faint; font.pixelSize: 12 } } } } }
    Panel { width: parent.width; title: "Charge limit"; T { width: parent.width; height: 40; wrapMode: Text.Wrap; color: O.dim; elide: Text.ElideNone; text: D.bat.limit ? "Charging stops at " + D.bat.limit + " %." : "This laptop's firmware offers Linux no way to stop charging early, so there is no switch for it here. If the BIOS setup has a battery care setting, that one works for Linux too." } }
}
