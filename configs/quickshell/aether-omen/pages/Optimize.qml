import QtQuick
import qs.core
import qs.ui
import qs.components
// What could be saved now, what has been changed, and the way back
Page {
    id: root
    property var tips: []
    property var changes: []
    property var panel: null
    property bool wait: true
    readonly property var b: D.bat
    readonly property bool out: b.status === "Discharging"
    readonly property var stats: D.live?.stats ?? ({})
    readonly property real mean: { D.rev; const v = D.series("batWatts", 180).map(p => p[1]).filter(x => x < 0); return v.length ? -v.reduce((a, x) => a + x, 0) / v.length : 0; }
    readonly property real best: Math.max(1, ...D.profiles.map(p => stats[p[0]]?.batSecs > 600 ? stats[p[0]].batW : 0))
    function load(): void { D.ask({ do: "advice" }, d => { root.tips = d ?? []; root.wait = false; }, true); D.ask({ do: "changes" }, d => root.changes = d ?? [], true); D.ask({ do: "panel" }, d => root.panel = d, true); }
    Component.onCompleted: load()
    Timer { interval: 15000; repeat: true; running: D.shown && D.on; onTriggered: root.load() }
    Timer { id: soon; interval: 1500; onTriggered: root.load() }
    function take(t: var): void { D.confirm({ title: t.title, text: t.saw + ". " + (t.risk && t.risk !== "None" ? t.risk : ""), yes: t.yes }, () => D.ask(t.act, () => soon.restart())); }
    function effects(n: real): string { return n >= 2 ? "No blur, shadows or animations" : n >= 1 ? "No blur or shadows" : "As you set them"; }

    Hero {
        width: root.width - 10; view: "power"; title: "Optimize"; note: root.out ? "Leaving the battery now, mean of 3 minutes" : "Plugged in: the battery is not used"
        value: root.out && root.mean > 0 ? root.mean : null; unit: "W"; digits: 1; word: root.out ? "" : "–"
        facts: [["Lasts another", root.out && root.mean > 0.5 && root.b.now ? O.time(root.b.now / root.mean) : "–"], ["Profile", D.named(D.profile.id) + (D.profile.over ? ", automatic" : "")], ["RTX", D.nv.state === "asleep" ? "Asleep" : D.live?.rtxAwake > 60 ? "Awake for " + O.time(D.live.rtxAwake / 3600) : "Awake"], ["Suggestions", root.wait ? "Looking" : root.tips.length]]
    }
    Panel {
        width: root.width - 10; title: "What would help now"; aside: "Nothing is done without you"
        Column { width: parent.width; spacing: 4
            P { visible: !root.wait && !root.tips.length; text: "Nothing stands out." }
            Repeater { model: root.tips.length; Item { id: c; required property int index; readonly property var r: root.tips[index] ?? ({}); width: parent.width; height: tx.height + 16
                Column { id: tx; y: 8; width: parent.width - go.width - 24; spacing: 2
                    T { width: parent.width; height: 22; text: c.r.title ?? ""; font.weight: Font.DemiBold }
                    P { font.pixelSize: 12; text: (c.r.saw ?? "") + "." }
                    P { visible: !!c.r.gain; font.pixelSize: 12; color: O.acc; text: "Gain: " + (c.r.gain ?? "") }
                    P { visible: !!c.r.risk && c.r.risk !== "None"; font.pixelSize: 11; color: O.faint; text: c.r.risk ?? "" } }
                Btn { id: go; visible: !!c.r.yes; width: visible ? implicitWidth : 0; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: c.r.yes ?? ""; onClicked: root.take(c.r) }
                Rectangle { visible: c.index > 0; width: parent.width; height: 1; color: O.line } } } }
    }
    Flows {
        Panel {
            width: root.part(2); height: 330; title: "Use on battery by profile"; aside: "Your own use, measured"
            Column { width: parent.width; spacing: 10
                Repeater { model: D.profiles; Item { id: s; required property var modelData; readonly property var v: root.stats[modelData[0]] ?? ({}); readonly property bool ok: v.batSecs > 600; width: parent.width; height: 34
                    T { width: 150; height: 20; text: s.modelData[1]; color: s.ok ? O.ink : O.faint; font.pixelSize: 12 } T { anchors.right: parent.right; height: 20; text: s.ok ? s.v.batW.toFixed(1) + " W, " + O.time((D.bat.full ?? 0) / s.v.batW) + " from full" : "Not measured yet"; color: s.ok ? O.dim : O.faint; font.pixelSize: 12 }
                    Rectangle { y: 24; width: parent.width; height: 3; radius: 1.5; color: O.well; Rectangle { width: s.ok ? parent.width * s.v.batW / root.best : 0; height: 3; radius: 1.5; color: O.acc } } } } }
        }
        Panel {
            width: root.part(2); height: 330; title: "Desktop"
            Column { width: parent.width; spacing: 6
                Fact { name: "Screen"; value: D.slow.hz ? O.n(D.slow.hz, 0) + " Hz" : "–" }
                Fact { name: "Effects now"; value: root.effects(D.profile.sets?.[D.profile.id]?.fx ?? 0) }
                Flip { visible: root.panel !== null; key: ""; title: "Panel power saving"; note: "Radeon feature, on battery. Slightly less contrast"; on: root.panel === true; onFlipped: v => D.ask({ do: "panel", on: v }, () => root.load()) }
                Dial { key: "saverBright"; title: "Battery Saver: brightness at most"; from: 10; to: 100; step: 5; show: v => v >= 100 ? "leave it" : v + " %" }
                Dial { key: "extremeBright"; title: "Extreme Battery: brightness at most"; from: 5; to: 100; step: 5; show: v => v >= 100 ? "leave it" : v + " %" }
                P { font.pixelSize: 11; color: O.faint; text: "Live wallpapers rest on battery, and movement is set under Wallpapers, Motion." } }
        }
    }
    Panel {
        width: root.width - 10; title: "Changes"; aside: root.changes.length ? root.changes.length + " noted" : ""
        Column { width: parent.width
            P { visible: !root.changes.length; text: "None yet. Everything lasting that is changed here is noted, with the way back." }
            Repeater { model: Math.min(40, root.changes.length); Item { id: h; required property int index; readonly property var r: root.changes[index] ?? ({}); width: parent.width; height: 36
                T { width: 110; height: 36; text: O.when(h.r.t); color: O.faint; font.pixelSize: 12 } T { x: 116; width: parent.width - 220; height: 36; text: h.r.what ?? ""; color: h.r.undone ? O.faint : O.ink; font { pixelSize: 12; strikeout: !!h.r.undone } }
                Btn { visible: !h.r.undone; anchors { right: parent.right; verticalCenter: parent.verticalCenter } height: 28; text: "Undo"; onClicked: D.ask({ do: "undo", id: h.r.id }, () => soon.restart()) } T { visible: !!h.r.undone; anchors.right: parent.right; height: 36; text: "Undone"; color: O.faint; font.pixelSize: 12 } } } }
    }
}
