import QtQuick
import qs.components
import qs.core

// Every operation passes through here: what changes, what to know, the exact commands, then your approval
Sheet {
    id: root
    readonly property var next: Nav.review
    property var p: null
    property int recipe: 0
    property bool details: false
    property bool read: false
    onNextChanged: if (next) { p = next; recipe = 0; details = false; read = false; phrase.input.text = ""; }
    open: next !== null
    onDismissed: Nav.review = null
    readonly property var recipes: p?.extra?.recipes ?? []
    readonly property var file: recipes[recipe] ?? null
    wide: recipes.length ? 980 : 660; high: recipes.length ? 860 : Math.max(250, Math.min(680, col.implicitHeight + view.y + 98))
    readonly property bool can: p !== null && !p.blocked && (!p.phrase || phrase.current.trim() === p.phrase) && (!recipes.length || read)
    function approve(): void { if (!can) return; Api.act("job.approve", { token: p.token, phrase: phrase.current }, () => { Nav.review = null; Nav.jobOpen = true; }); }

    Label { id: title; width: parent.width; height: 28; text: root.p?.title ?? ""; font { family: "Inter Display"; pixelSize: 19; weight: Font.DemiBold } }
    Row { id: facts; y: 34; spacing: 18; height: 20; Repeater { model: root.p?.facts ?? []; Row { required property var modelData; spacing: 6; Label { text: modelData[0]; color: Theme.textFaint; font.pixelSize: 12 } Label { text: modelData[1]; font.pixelSize: 12 } } } }
    Flickable {
        id: view
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: root.p?.facts.length ? 64 : 38; bottom: foot.top; bottomMargin: 14 } contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width - 10; spacing: 10
            Rectangle {
                width: parent.width; visible: !!root.p?.blocked; height: why.implicitHeight + 24; radius: 12; color: Qt.alpha(Theme.red, 0.13); border { width: 1; color: Qt.alpha(Theme.red, 0.4) }
                Icon { x: 12; y: 12; name: "block"; size: 18; color: Theme.red }
                Note { id: why; x: 40; y: 12; width: parent.width - 54; text: root.p?.blocked ?? ""; color: Theme.text }
            }
            Repeater {
                model: root.p?.warnings ?? []
                Item {
                    required property var modelData
                    readonly property bool hard: modelData.level === "danger"
                    width: col.width; height: words.implicitHeight + 4
                    Icon { y: 1; name: parent.hard ? "warning" : parent.modelData.level === "warn" ? "error" : "info"; size: 17; color: parent.hard ? Theme.red : Theme.textMuted }
                    Note { id: words; x: 28; width: parent.width - 28; text: parent.modelData.text; color: parent.modelData.level === "note" ? Theme.textMuted : Theme.text }
                }
            }
            // AUR: the recipe itself
            Column {
                width: parent.width; spacing: 8; visible: root.recipes.length > 0
                Flow { width: parent.width; spacing: 6; Repeater { model: root.recipes; Chip { required property var modelData; required property int index; text: modelData.name; on: root.recipe === index; onClicked: root.recipe = index } } }
                Note { visible: !!root.file; text: root.file ? `Maintained by ${root.file.maintainer || "nobody"}, ${root.file.votes} votes. Version of the recipe: ${root.file.commit.slice(0, 10)}. ${root.file.diff ? "The changes since you last built it come first." : ""}` : "" }
                Code { width: parent.width; height: 330; text: root.file ? (root.file.diff ? "——— Changes since your last build ———\n" + root.file.diff + "\n\n" : "") + root.file.files.map(f => `——— ${f.name} ———\n${f.text}`).join("\n\n") : "" }
                Row { spacing: 10; Toggle { on: root.read; onToggled: root.read = !root.read; anchors.verticalCenter: parent.verticalCenter } Label { height: 28; text: root.recipes.length > 1 ? `I have read all ${root.recipes.length} recipes and trust them` : "I have read the recipe and trust it" } }
            }
            Code { visible: !!root.p?.extra?.diff; width: parent.width; height: 190; text: root.p?.extra?.diff ?? "" }
            Repeater {
                model: (root.p?.items ?? []).slice(0, 400)
                Rectangle {
                    id: it
                    required property var modelData
                    width: col.width; height: 34; radius: 9; color: Theme.surface
                    Icon { x: 9; height: 34; size: 16; name: ({ install: "add", remove: "remove", "delete": "delete", upgrade: "arrow_upward" })[it.modelData.action] ?? "edit"; color: it.modelData.critical && it.modelData.action === "remove" ? Theme.red : Theme.textMuted }
                    Label { id: n; x: 34; height: 34; width: Math.min(implicitWidth, parent.width * 0.42); text: it.modelData.name; font.pixelSize: 12 }
                    Label { x: n.x + n.width + 10; height: 34; width: Math.max(0, right.x - x - 10); color: Theme.textFaint; font.pixelSize: 11; text: [it.modelData.critical, it.modelData.note].filter(v => v).join("  ·  ") }
                    Row { id: right; anchors { right: parent.right; rightMargin: 12 } spacing: 12
                        Label { height: 34; color: Theme.textMuted; font.pixelSize: 11; text: it.modelData.old && it.modelData.new ? `${it.modelData.old}  →  ${it.modelData.new}` : it.modelData.new || it.modelData.old }
                        Label { height: 34; visible: !!(it.modelData.download || it.modelData.size); color: Theme.textMuted; font.pixelSize: 11; text: Api.size(it.modelData.download || Math.abs(it.modelData.size)) } }
                }
            }
            Chip { icon: root.details ? "expand_less" : "terminal"; text: "What runs"; visible: (root.p?.commands.length ?? 0) > 0; onClicked: root.details = !root.details }
            Code { visible: root.details; width: parent.width; height: Math.min(200, 40 + 34 * (root.p?.commands.length ?? 0)); text: (root.p?.commands ?? []).join("\n") }
        }
    }
    Scroll { view: view }
    Item {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 34
        Row { spacing: 10; visible: !!root.p?.phrase && !root.p?.blocked; Label { height: 34; text: "Type"; color: Theme.textMuted } Label { height: 34; text: root.p?.phrase ?? ""; font.weight: Font.Bold } Label { height: 34; text: "to confirm"; color: Theme.textMuted } Field { id: phrase; width: 190; height: 34; input.onAccepted: root.approve() } }
        Row {
            anchors.right: parent.right; spacing: 8
            Chip { implicitHeight: 34; visible: !!root.p?.blocked && !!root.p?.extra?.dependents; danger: true; text: "Show removing all of them"; onClicked: Api.plan("plan.remove", { pk: root.p.items.map(i => i.name), dependents: true }) }
            Chip { implicitHeight: 34; text: root.p?.blocked ? "Close" : "Cancel"; onClicked: Nav.review = null }
            Rectangle {
                visible: !root.p?.blocked; implicitWidth: go.implicitWidth + 36; implicitHeight: 34; radius: 9; opacity: root.can ? 1 : 0.35
                color: root.p?.danger ? Theme.red : Theme.accent; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                Label { id: go; anchors.centerIn: parent; text: root.p?.verb ?? ""; color: root.p?.danger ? "#ffffff" : Theme.accentInk; font.weight: Font.DemiBold }
                MouseArea { anchors.fill: parent; enabled: root.can; onClicked: root.approve() }
            }
        }
    }
}
