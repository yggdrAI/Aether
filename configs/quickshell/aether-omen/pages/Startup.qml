import QtQuick
import qs.core
import qs.ui
import qs.components
// What starts with the desktop. Your own entries and system ones can be switched; the file in /etc is never touched.
Item {
    id: root
    property var list: []
    property bool all: false
    property string pick: ""
    property bool wait: true
    readonly property var rows: list.filter(e => all || e.here || !e.on).sort((a, b) => (b.here && b.on) - (a.here && a.on) || (b.cpu ?? -1) - (a.cpu ?? -1) || a.name.localeCompare(b.name))
    readonly property var sel: list.find(e => e.id === pick) ?? null
    function load(): void { D.ask({ do: "startup" }, d => { root.list = d ?? []; root.wait = false; }); }
    Component.onCompleted: load()
    Flow { id: tools; width: parent.width - 10; spacing: 10; Pick { options: [[false, "Starts here"], [true, "Everything"]]; value: root.all; onPicked: v => root.all = v } Btn { height: 30; icon: "refresh"; text: "Read again"; onClicked: root.load() } M { height: 30; text: root.list.filter(e => e.here && e.on).length + " start with this desktop, " + root.list.filter(e => !e.on).length + " switched off" } }
    Table { id: t; y: tools.height + 12; width: parent.width - 10 - (side.visible ? side.width + 14 : 0); height: parent.height - y - 14; rows: root.rows; picked: root.pick; line: 34; empty: root.wait ? "Reading" : "Nothing starts by itself"; onChosen: r => root.pick = r.id
        cols: [{ k: "name", name: "Name", left: true, show: r => r.name }, { k: "kind", name: "Kind", w: 110, show: r => ({ app: "Program", unit: "Service", service: "Service", hypr: "Hyprland" })[r.kind] ?? r.kind }, { k: "on", name: "State", w: 130, show: r => !r.on ? "Switched off" : !r.here ? "Not used here" : r.state === "active" ? "Running" : "Finished", tone: r => !r.on ? O.warm : r.here && r.state === "active" ? O.acc : O.dim }, { k: "cpu", name: "CPU time", w: 100, show: r => r.cpu === null ? "–" : r.cpu < 60 ? r.cpu.toFixed(1) + " s" : (r.cpu / 60).toFixed(1) + " min" }, { k: "mem", name: "Memory", w: 100, show: r => O.mem(r.mem) }] }
    Panel { id: side; visible: root.sel !== null && root.width > 860; x: parent.width - width - 10; y: t.y; width: 330; title: root.sel?.name ?? ""; icon: "rocket_launch"
        Column { width: parent.width; spacing: 10
            P { visible: !!text; text: root.sel?.note ?? "" } P { visible: !!text; color: O.ice; text: root.sel?.why ?? "" }
            Flip { visible: root.sel?.kind === "app"; key: ""; title: "Start with the desktop"; note: "Counts from the next login"; on: root.sel?.on ?? false; onFlipped: v => { const e = root.sel; const go = () => D.ask({ do: "autostart", id: e.id, on: v }, () => root.load()); if (v) go(); else D.confirm({ title: "Stop starting " + e.name + "?", text: "It is not removed, and what runs now goes on. A small file in your own folder switches it off; you can switch it on again here.", yes: "Switch off" }, go); } }
            Btn { visible: root.sel?.kind !== "app" && !!root.sel; text: "Open in Services"; onClicked: Nav.go("services", "user", root.sel.id) }
            Fact { name: "CPU time so far"; value: root.sel?.cpu === null || !root.sel ? "–" : root.sel.cpu.toFixed(1) + " s" } Fact { name: "Memory now"; value: O.mem(root.sel?.mem) }
            M { text: "Command"; font.pixelSize: 10; color: O.faint } M { width: parent.width; wrapMode: Text.WrapAnywhere; text: root.sel?.exec ?? ""; color: O.ink } M { text: "File"; font.pixelSize: 10; color: O.faint } M { width: parent.width; wrapMode: Text.WrapAnywhere; text: root.sel?.file ?? "" }
            P { font.pixelSize: 11; color: O.faint; text: "Cost is what systemd has counted since it started. Programs that ended show their total." } } }
}
