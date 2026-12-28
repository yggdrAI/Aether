import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

Item {
    id: root
    property var h: ({ log: [], jobs: [] })
    property string filter: "all"
    function load(): void { Api.call("history", null, r => h = r); }
    Component.onCompleted: load()
    Connections { target: Api; function onChanged() { root.load(); } }
    readonly property var rows: {
        const q = find.current.trim().toLowerCase(), mine = h.jobs.map(j => ({ job: j, time: j.finished, action: j.state === "failed" ? "failed" : j.state, name: j.title, detail: j.error }));
        const l = filter === "here" ? mine : filter === "failed" ? [...mine.filter(j => j.action === "failed"), ...h.log.filter(e => e.action === "failed")] : h.log.filter(e => filter === "all" ? e.action !== "command" : filter === "installed" ? ["installed", "reinstalled"].includes(e.action) : filter === "upgraded" ? ["upgraded", "downgraded"].includes(e.action) : e.action === filter);
        const all = filter === "all" ? [...l, ...mine.filter(j => j.action === "failed")] : l; return all.filter(e => !q || e.name.toLowerCase().includes(q)).sort((a, b) => b.time - a.time).slice(0, 1500).map((e, i) => Object.assign({ key: i + e.name + e.time }, e));
    }
    Flow { id: top; width: parent.width - 220; spacing: 6; Repeater { model: [["all", "Everything"], ["installed", "Installed"], ["upgraded", "Updated"], ["removed", "Removed"], ["failed", "Failed"], ["command", "Commands"], ["here", "Done here"]]; Chip { required property var modelData; text: modelData[1]; on: root.filter === modelData[0]; onClicked: root.filter = modelData[0] } } }
    Field { id: find; anchors.right: parent.right; width: 206; height: 30; icon: "search"; hint: "Search activity" }
    ListView {
        id: list
        anchors { fill: parent; topMargin: Math.max(40, top.height + 10); rightMargin: 8 } clip: true; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
        model: ScriptModel { values: root.rows; objectProp: "key" }
        delegate: Row2 { id: r; required property var modelData; width: list.width; height: 44; clickable: !!modelData.job || !["failed", "command"].includes(modelData.action)
            symbol: ({ installed: "add_circle", reinstalled: "refresh", upgraded: "arrow_circle_up", downgraded: "arrow_circle_down", removed: "do_not_disturb_on", failed: "error", done: "check_circle", cancelled: "cancel", command: "terminal" })[modelData.action] ?? "info"
            title: modelData.name; note: modelData.job ? modelData.detail || "" : ""; aether: modelData.action === "command"; onClicked: modelData.job ? Nav.logOf = modelData.job.id : Nav.find("packages", modelData.name)
            Label { height: 28; text: [r.modelData.old, r.modelData.new].filter(v => v).join("  →  "); color: Theme.textFaint; font.pixelSize: 11 } Label { height: 28; visible: r.modelData.action !== "command"; text: ({ installed: "Installed", reinstalled: "Reinstalled", upgraded: "Updated", downgraded: "Downgraded", removed: "Removed", failed: "Failed", done: "Done", cancelled: "Cancelled" })[r.modelData.action] ?? ""; color: r.modelData.action === "failed" ? Theme.red : Theme.textMuted; font.pixelSize: 11 }
            Label { height: 28; width: 116; horizontalAlignment: Text.AlignRight; text: Qt.formatDateTime(new Date(r.modelData.time * 1000), "d MMM yyyy, hh:mm"); color: Theme.textFaint; font.pixelSize: 11 } }
    }
    Scroll { view: list }
    Empty { anchors.centerIn: parent; visible: !root.rows.length; icon: "history"; text: "Nothing here yet" }
}
