import QtQuick
import QtQuick.Dialogs
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var list: []
    property string naming: ""     // profile being named, or "new"
    property var cmp: null
    property string first: "default"
    property string second: ""
    function load(): void { Api.call("profiles", null, r => { list = r; if (!second) second = r.find(p => p.active && p.id !== "default")?.id ?? "custom"; }); }
    Component.onCompleted: load()
    Connections { target: Store; function onFresh() { root.load(); } }
    function compare(): void { Api.act("compare", { a: first, b: second }, r => cmp = r); }
    Card {
        Item { width: parent.width; height: 28; Head { height: 28; text: "Profiles" }
            Row { anchors.right: parent.right; spacing: 6; Chip { icon: "add"; text: "New from the current one"; onClicked: root.naming = root.naming === "new" ? "" : "new" } Chip { icon: "upload_file"; text: "Import"; onClicked: file.open() } } }
        Note { text: "A profile is a set of changes on top of your configuration files. Switching shows you first what would be different, and can be undone. Default is always your files as they are."; color: Theme.textFaint }
        Row { visible: root.naming === "new"; spacing: 6; Field { id: fresh; width: 260; hint: "Name of the new profile" } Chip { implicitHeight: 32; on: true; text: "Create"; onClicked: Api.act("profile.new", { title: fresh.current }, r => { root.naming = ""; fresh.input.text = ""; root.load(); Nav.say("Created. Switch to it to change it."); }) } }
        Repeater {
            model: root.list
            Column {
                id: p
                required property var modelData
                width: parent.width
                Row2 {
                    x: -8; width: parent.width + 16; chosen: p.modelData.active; clickable: !p.modelData.active; title: p.modelData.title; note: [p.modelData.note, p.modelData.template ? "Not set up yet" : p.modelData.id === "default" ? "" : p.modelData.changes + (p.modelData.changes === 1 ? " change" : " changes")].filter(x => x).join("  ·  ")
                    symbol: ({ "default": "home", windows: "window", macos: "keyboard_command_key", gaming: "sports_esports", productivity: "task_alt", development: "code", custom: "bolt" })[p.modelData.id] ?? "layers"
                    onClicked: Api.act("plan", { id: p.modelData.id }, r => Nav.plan = r)
                    Tag { anchors.verticalCenter: parent.verticalCenter; visible: p.modelData.active; strong: true; tint: Theme.accent; text: "In use" }
                    Chip { visible: !p.modelData.active; text: p.modelData.template ? "Set up" : "Switch"; onClicked: Api.act("plan", { id: p.modelData.id }, r => Nav.plan = r) }
                    Chip { visible: p.modelData.changes > 0; icon: "content_copy"; onClicked: Api.act("profile.new", { from: p.modelData.id }, r => { root.load(); Nav.say("Duplicated"); }) }
                    Chip { visible: p.modelData.changes > 0; icon: "download"; onClicked: Api.act("export", { id: p.modelData.id }, r => Nav.say("Saved as " + r.path)) }
                    Chip { visible: !p.modelData.builtin; icon: "edit"; onClicked: root.naming = root.naming === p.modelData.id ? "" : p.modelData.id }
                    Chip { visible: !p.modelData.active && p.modelData.builtin && p.modelData.changes > 0; icon: "restart_alt"; onClicked: Api.act("profile.edit", { id: p.modelData.id, reset: true }, r => { root.list = r; Nav.say("Emptied. It can be set up again.", false, true); }) }
                    Chip { visible: !p.modelData.active && !p.modelData.builtin; danger: true; icon: "delete"; onClicked: Api.act("profile.edit", { id: p.modelData.id, "delete": true }, r => { root.list = r; Nav.say("Deleted " + p.modelData.title, false, true); }) }
                }
                Row { x: 40; visible: root.naming === p.modelData.id; spacing: 6; bottomPadding: 8; Field { id: nm; width: 260; text: p.modelData.title } Chip { implicitHeight: 32; on: true; text: "Rename"; onClicked: Api.act("profile.edit", { id: p.modelData.id, title: nm.current }, r => { root.naming = ""; root.list = r; }) } }
            }
        }
    }
    Card {
        Head { text: "Compare" }
        Choice { width: parent.width; options: root.list.filter(p => !p.template).map(p => [p.id, p.title]); value: root.first; onPicked: v => { root.first = v; root.cmp = null; } }
        Choice { width: parent.width; options: root.list.filter(p => !p.template).map(p => [p.id, p.title]); value: root.second; onPicked: v => { root.second = v; root.cmp = null; } }
        Row { spacing: 10; Chip { icon: "compare_arrows"; text: "Compare these two"; enabled: root.first !== root.second && root.second !== ""; onClicked: root.compare() } Label { visible: !!root.cmp; height: 28; color: Theme.textMuted; font.pixelSize: 12; text: root.cmp ? (root.cmp.rows.length ? `${root.cmp.rows.length} different, ${root.cmp.same} the same` : "No difference") : "" } }
        Diff { visible: (root.cmp?.rows.length ?? 0) > 0; width: parent.width; rows: root.cmp?.rows ?? []; before: root.cmp?.a ?? ""; after: root.cmp?.b ?? "" }
    }
    FileDialog { id: file; title: "Choose a Aether Keys profile"; nameFilters: ["Aether Keys profiles (*.json)"]; onAccepted: Api.act("import", { path: decodeURIComponent(selectedFile.toString()) }, id => { root.load(); Api.act("plan", { id }, r => Nav.plan = r); }) }
}
