import QtQuick
import QtQuick.Dialogs
import qs.components
import qs.core
import qs.ui

// Icon collections and themes, and backups of everything personal
Page {
    id: root
    property var sets: ({})
    property var themes: []
    property var backups: []
    property var incoming: null
    function load(): void { Api.call("icons.collections", null, r => sets = r); Api.call("backups", null, r => backups = r); }
    Component.onCompleted: { load(); Api.call("icons.themes", null, r => themes = r.filter(t => !["default", "Bibata-Modern-Ice"].includes(t.id))); }
    Connections { target: Api; function onChanged() { root.load(); } }
    readonly property var mine: Store.apps.filter(a => a.changed)
    Card {
        Head { text: "Icon collections" }
        Note { text: "A collection remembers the icons you gave your apps, so you can switch between styles."; color: Theme.textFaint }
        Repeater { model: Object.keys(root.sets); Line { id: c; required property string modelData; title: modelData; note: `${Object.keys(root.sets[modelData]).length} icons`; Row { spacing: 6; Repeater { model: Object.values(root.sets[c.modelData]).slice(0, 6); AppIcon { required property string modelData; anchors.verticalCenter: parent.verticalCenter; implicitSize: 24; icon: modelData } } Chip { text: "Use"; onClicked: Api.act("icons.use", { name: c.modelData }, n => Nav.say(`${n} icons changed`)) } Chip { icon: "delete"; onClicked: Api.act("icons.delete", { name: c.modelData }) } } } }
        Row { spacing: 6; Field { id: cn; width: 240; hint: "Name for the current icons" } Chip { implicitHeight: 32; icon: "save"; text: "Save current icons"; onClicked: Api.act("icons.save", { name: cn.current }, () => { cn.input.text = ""; Nav.say("Saved"); }) } Chip { implicitHeight: 32; icon: "undo"; text: "Original icons"; onClicked: Api.act("icons.reset", null, () => Nav.say("Every app has its own icon again")) } }
    }
    Card { Head { text: "Use an icon theme for your apps" } Note { text: "Changes only the apps the theme has a picture for."; color: Theme.textFaint } Flow { width: parent.width; spacing: 6; Repeater { model: root.themes; Chip { required property var modelData; text: modelData.name; onClicked: Api.act("icons.theme", { theme: modelData.id }, n => Nav.say(`${n} icons changed`)) } } } }
    Card { visible: root.mine.length > 0; spacing: 2; Head { text: "Changed applications" } Repeater { model: root.mine; Row2 { id: m; required property var modelData; x: -8; width: parent.width + 16; icon: modelData.icon || "application-x-executable"; title: modelData.name; onClicked: Nav.open(modelData.id, "look"); Chip { icon: "restart_alt"; text: "Restore"; onClicked: Api.act("entry.restore", { id: m.modelData.id }) } } } }
    Card {
        Head { text: "Backup" }
        Note { text: "Icons, names, shortcuts, dock, launcher groups, favourites and visibility. Never the programs themselves or their data."; color: Theme.textFaint }
        Row { spacing: 6; Chip { implicitHeight: 32; on: true; icon: "undo"; text: "Go back one change"; onClicked: Api.act("backup.undo", null, r => Nav.say("Undone: " + r.note)) } Chip { implicitHeight: 32; icon: "upload"; text: "Export"; onClicked: out.open() } Chip { implicitHeight: 32; icon: "download"; text: "Import"; onClicked: inn.open() } }
        Column {
            visible: !!root.incoming; width: parent.width; spacing: 8
            Note { color: Theme.text; text: root.incoming ? `This backup from ${Api.when(root.incoming.r.time)} has ${root.incoming.r.pins} dock pins, ${root.incoming.r.changed} changed apps and ${root.incoming.r.icons} icons. It replaces your current personalisation, which is kept so you can go back.` : "" }
            Note { visible: (root.incoming?.r.commands.length ?? 0) > 0; color: Theme.red; text: "It brings these commands, which run when you start the shortcut. Import it only if you know them:" }
            Code { visible: (root.incoming?.r.commands.length ?? 0) > 0; width: parent.width; height: 120; text: (root.incoming?.r.commands ?? []).map(c => `${c.name}:  ${c.exec}`).join("\n") }
            Row { spacing: 6; Chip { on: true; text: "Restore this backup"; onClicked: { const i = root.incoming; root.incoming = null; Api.act("backup.apply", i.p, () => Nav.say("Restored")); } } Chip { text: "Cancel"; onClicked: root.incoming = null } }
        }
    }
    Card { visible: root.backups.length > 0; spacing: 2; Head { text: "Earlier states" } Note { text: "Taken automatically before each change."; color: Theme.textFaint } Repeater { model: root.backups.slice(0, 20); Row2 { id: b; required property var modelData; x: -8; width: parent.width + 16; clickable: false; symbol: "history"; title: "Before: " + modelData.note; note: Qt.formatDateTime(new Date(modelData.time * 1000), "d MMM, hh:mm"); Chip { text: "Restore"; onClicked: Api.act("backup.preview", { id: b.modelData.id }, r => { root.incoming = { r, p: { id: b.modelData.id } }; root.contentY = 0; }) } } } }
    FileDialog { id: out; title: "Export personalisation"; fileMode: FileDialog.SaveFile; defaultSuffix: "zip"; nameFilters: ["Backup (*.zip)"]; onAccepted: Api.act("backup.export", { path: decodeURIComponent(selectedFile.toString()) }, p => Nav.say("Saved " + Store.home(p))) }
    FileDialog { id: inn; title: "Import personalisation"; nameFilters: ["Backup (*.zip)"]; onAccepted: { const path = decodeURIComponent(selectedFile.toString()); Api.act("backup.preview", { path }, r => root.incoming = { r, p: { path } }); } }
}
