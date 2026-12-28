import QtQuick
import qs.core
import qs.ui
import qs.components
Page {
    id: root
    readonly property var p: D.profile.power ?? ({})
    function words(e: string): string { return ({ performance: "Full speed at once", balance_performance: "Leans to speed", balance_power: "Leans to saving", power: "Saves power", default: "Chip decides" })[e] ?? (e || "–"); }
    // From the service itself, so a card cannot promise what is not set
    function sets(id: string): string { const s = D.profile.sets?.[id]; if (!s) return ""; const o = [({ "power-saver": "Low power", balanced: "Balanced power", performance: "Full power" })[s.power], s.hz === 60 ? "60 Hz" : s.hz > 60 ? "highest rate" : "screen rate as it is"]; if (s.bright > 0) o.push("brightness " + (s.cap ? "at most " : "") + s.bright + " %"); if (s.fx >= 2) o.push("no blur, shadows or animations"); else if (s.fx >= 1) o.push("no blur or shadows"); if (s.panel) o.push("panel saving"); return o.join(", "); }
    Flows {
        Repeater { model: D.profiles
            Panel { id: c; required property var modelData; readonly property bool on: D.profile.id === modelData[0]; readonly property var s: D.live?.stats?.[modelData[0]] ?? ({}); width: root.part(Math.min(3, D.profiles.length)); height: 330; link: !on; onOpened: D.send({ do: "profile", id: modelData[0] })
                Rectangle { x: -20; y: -20; width: c.width; height: c.height; radius: 20; color: O.ink_(0.07); opacity: c.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.ms(200) } } }
                Rectangle { width: 42; height: 42; radius: 21; color: c.on ? O.ink_(0.92) : O.ink_(0.07); Icon { anchors.centerIn: parent; name: c.modelData[2]; size: 22; color: c.on ? "#0b0c0e" : O.ink } }
                T { visible: c.on; anchors.right: parent.right; y: 10; text: "Active"; color: O.dim; font.pixelSize: 11 }
                T { y: 54; text: c.modelData[1]; font { pixelSize: 17; weight: Font.DemiBold } }
                T { y: 78; width: parent.width; height: 52; wrapMode: Text.Wrap; elide: Text.ElideNone; verticalAlignment: Text.AlignTop; text: root.sets(c.modelData[0]) || c.modelData[3]; color: O.dim; font.pixelSize: 12 }
                Column { y: 140; width: parent.width; Cap { height: 22; text: c.s.secs > 60 ? "Measured over " + O.time(c.s.secs / 3600) : "Not measured yet" } Fact { name: "Chip power"; value: c.s.secs > 60 ? c.s.cpuW.toFixed(1) + " W" : "–" } Fact { name: "Heat"; value: c.s.secs > 60 ? c.s.cpuT.toFixed(0) + " °C" : "–" } Fact { name: "Processor load"; value: c.s.secs > 60 ? c.s.util.toFixed(0) + " %" : "–" } Fact { name: "On battery"; value: c.s.batSecs > 60 ? c.s.batW.toFixed(1) + " W, " + O.time((D.bat.full ?? 0) / c.s.batW) : "–" } } } } }
    Flows {
        Panel { width: root.part(2); height: 292; title: "In force now"; icon: "tune"; aside: D.named(D.profile.id)
            Column { width: parent.width; Fact { name: "Firmware profile"; value: root.p.platform || "–" } Fact { name: "Processor preference"; value: root.words(root.p.epp) } Fact { name: "Clock range"; value: O.n((root.p.min ?? 0) / 1000, 1) + " to " + O.n((root.p.max ?? 0) / 1000, 1) + " GHz" } Fact { name: "Boost"; value: root.p.boost === true ? "On" : root.p.boost === false ? "Off" : "–" } Fact { name: "Driver, governor"; value: (root.p.driver || "–") + ", " + (root.p.governor || "–") } Fact { name: "RTX power limit"; value: D.nv.limit ? O.n(D.nv.limit, 0) + " W" : "Known once the card is awake" } Fact { name: "Screen"; value: D.slow.hz ? O.n(D.slow.hz, 0) + " Hz" : "–" } Fact { name: "Fans"; value: ({ auto: "Automatic", max: "Full speed", manual: "By hand" })[D.live?.fanMode] ?? "–" } } }
        Panel { width: root.part(2); height: 292; title: "What the profiles do"; icon: "info"
            T { width: parent.width; height: parent.height; wrapMode: Text.Wrap; elide: Text.ElideNone; verticalAlignment: Text.AlignTop; color: O.dim; lineHeight: 1.35; font.pixelSize: 12; text: "Each profile sets the firmware's own mode and how eagerly the processor speeds up, through the system's power service. The status menu switches the same thing.\n\nExtreme Battery, Silent and Battery Saver use the same firmware mode, because yours has three: low power, balanced and performance. They differ in the screen and the effects. Brightness is only ever lowered, and put back unless you changed it. Gaming is performance with the screen at its highest rate; the firmware has nothing above it. Fan curves, voltages and power limits are not changed by any profile.\n\nThe figures on the cards are averages from your own use, so a profile used for games shows more." } } }
    Panel { width: parent.width; height: 210; title: "Power and heat"; legend: g.lines; Graph { id: g; width: parent.width; height: parent.height; to: 110; show: v => v.toFixed(0); lines: [["cpuWatts", "Chip power, W", O.acc], ["cpuTemp", "Processor, °C", O.warm], ["nvWatts", "RTX power, W", O.steel]] } }
}
