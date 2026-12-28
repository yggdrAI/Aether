import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    readonly property var list: D.conf.custom ?? []
    function put(id: string, k: string, v: var): void { D.set("custom", list.map(c => c.id === id ? Object.assign({}, c, { [k]: v }) : c)); }
    Panel { width: root.width - 10; title: "Your own profiles"; icon: "tune"; Column { width: parent.width; spacing: 12; P { text: "A profile sets what this laptop supports: the firmware's power mode, the screen's rate and brightness, and the desktop's effects. Fan curves, clocks and voltages are not among them." } Row { spacing: 8; Input { id: name; hint: "Name, for example Reading"; most: 24; onAccepted: add.clicked() } Btn { id: add; text: "Add"; icon: "add"; enabled: root.list.length < 8; onClicked: { const n = name.text.trim(); if (!n) return; let i = 1; while (root.list.some(c => c.id === "c" + i)) i++; D.set("custom", [...root.list, { id: "c" + i, name: n, power: "balanced", hz: 0, bright: 0 }]); name.text = ""; } } } } }
    Flows { Repeater { model: root.list.length; Panel { id: c; required property int index; readonly property var p: root.list[index] ?? ({}); width: root.part(3); height: 350; lit: D.profile.id === p.id; title: p.name ?? ""; aside: lit ? "Active" : ""; asideColor: O.acc
        Column { width: parent.width; spacing: 9; M { text: "Power mode"; font.pixelSize: 10; color: O.faint } Pick { options: [["power-saver", "Low"], ["balanced", "Balanced"], ["performance", "Full"]]; value: c.p.power; onPicked: v => root.put(c.p.id, "power", v) } M { text: "Screen"; font.pixelSize: 10; color: O.faint } Pick { options: [[0, "Leave it"], [60, "60 Hz"], [999, "Highest"]]; value: c.p.hz; onPicked: v => root.put(c.p.id, "hz", v) } M { text: "Effects"; font.pixelSize: 10; color: O.faint } Pick { options: [[0, "Full"], [1, "No blur"], [2, "None"]]; value: c.p.fx ?? 0; onPicked: v => root.put(c.p.id, "fx", v) }
            Dial { title: "Brightness"; from: 0; to: 100; step: 5; given: c.p.bright ?? 0; show: v => v < 5 ? "leave it" : v + " %"; onPicked: v => root.put(c.p.id, "bright", v < 5 ? 0 : v) }
            Row { spacing: 8; Btn { text: "Use"; strong: true; enabled: !c.lit; onClicked: D.send({ do: "profile", id: c.p.id }) } Btn { text: "Remove"; enabled: !c.lit; onClicked: { const id = c.p.id; D.confirm({ title: "Remove " + c.p.name + "?", text: "Rules that use it leave the profile alone from then on.", yes: "Remove" }, () => D.set("custom", root.list.filter(x => x.id !== id))); } } } } } } }
}
