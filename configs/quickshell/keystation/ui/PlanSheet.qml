import QtQuick
import qs.components
import qs.core

// What a profile would change. Nothing happens before you press the button.
Sheet {
    id: root
    readonly property var p: Nav.plan
    property var picks: ({})
    open: !!p; wide: 780; high: p?.template ? 680 : Math.min(680, 230 + 34 * (p?.rows?.length ?? 0) + 34 * (p?.conflicts?.length ?? 0) + (p?.commands?.length ? 260 : 0))
    onDismissed: Nav.plan = null
    onPChanged: { const o = {}; for (const r of p?.template ?? []) o[r.n] = r.pick; picks = o; flick.contentY = 0; }
    readonly property var chosen: Object.keys(picks).filter(k => picks[k]).map(Number)
    readonly property int replaced: (p?.template ?? []).filter(r => picks[r.n] && r.state === "conflict").length
    Label { height: 28; text: (root.p?.template ? "Set up " : "Switch to ") + (root.p?.title ?? ""); font { family: "Inter Display"; pixelSize: 18; weight: Font.DemiBold } }
    Note { y: 30; width: parent.width; text: root.p?.template ? (root.p?.note ?? "") + ". Choose what you want; anything that would replace a shortcut of yours is off until you tick it." : root.p?.note ?? "" }
    Flickable {
        id: flick
        anchors { fill: parent; topMargin: 70; bottomMargin: 46 } contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width - 10; spacing: 4
            Repeater {
                model: root.p?.template ?? []
                Rectangle {
                    id: r
                    required property var modelData
                    readonly property bool can: !["done", "missing"].includes(modelData.state)
                    readonly property bool on: !!root.picks[modelData.n]
                    width: col.width; height: 46; radius: 12; color: t.containsMouse && can ? Theme.surfaceHover : "transparent"; opacity: can ? 1 : 0.55
                    MouseArea { id: t; anchors.fill: parent; hoverEnabled: true; enabled: r.can; onClicked: root.picks = Object.assign({}, root.picks, { [r.modelData.n]: !r.on }) }
                    Icon { x: 8; height: 46; size: 21; fill: r.on ? 1 : 0; name: !r.can ? (r.modelData.state === "done" ? "check" : "block") : r.on ? "check_box" : "check_box_outline_blank"; color: r.on ? Theme.accent : Theme.textMuted }
                    Combo { x: 42; anchors.verticalCenter: parent.verticalCenter; size: 23; caps: [[r.modelData.caps]] }
                    Column { x: 250; width: parent.width - 260; anchors.verticalCenter: parent.verticalCenter; spacing: 1; Label { width: parent.width; text: r.modelData.name; textFormat: Text.PlainText } Label { width: parent.width; visible: text !== ""; text: r.modelData.state === "conflict" ? r.modelData.note + (r.on ? ". That will be turned off" : "") : r.modelData.note; textFormat: Text.PlainText; font.pixelSize: 11; color: r.modelData.state === "conflict" ? Theme.red : Theme.textFaint } }
                }
            }
            Note { visible: !!root.p?.rows && !root.p.rows.length; text: "There is no difference to what you use now." }
            Diff { visible: (root.p?.rows?.length ?? 0) > 0; width: parent.width; rows: root.p?.rows ?? []; before: "Now: " + (root.p?.from ?? ""); after: root.p?.title ?? "" }
            Repeater { model: root.p?.conflicts ?? []; Row { id: c; required property var modelData; topPadding: 8; spacing: 8; Icon { name: "error"; size: 17; color: Theme.red } Note { width: col.width - 30; text: c.modelData.title + ". " + c.modelData.text } } }
            Column { visible: (root.p?.commands?.length ?? 0) > 0; width: parent.width; topPadding: 10; spacing: 6; Head { text: "Commands in this imported profile" } Note { text: "They run when you press their keys. Read them if the file is not your own." } Code { width: parent.width; height: Math.min(200, 26 + 17 * (root.p?.commands?.length ?? 0)); text: (root.p?.commands ?? []).join("\n") } }
        }
        Scroll { view: flick }
    }
    Label { anchors.bottom: parent.bottom; height: 32; color: Theme.textMuted; font.pixelSize: 12; text: root.p?.template ? `${root.chosen.length} chosen` + (root.replaced ? `, ${root.replaced} replace a shortcut you have` : "") : "" }
    Row { anchors { bottom: parent.bottom; right: parent.right } spacing: 6; Chip { implicitHeight: 32; text: "Cancel"; onClicked: Nav.plan = null }
        Chip { implicitHeight: 32; on: true; enabled: !Nav.busy && (!root.p?.template || root.chosen.length > 0); icon: "check"; text: Nav.busy ? "Checking with Hyprland" : root.replaced ? `Replace ${root.replaced} and switch` : "Switch"; onClicked: { const q = { id: root.p.id }; if (root.p.template) q.pick = root.chosen; Store.change("use", q, () => Nav.plan = null); } } }
}
