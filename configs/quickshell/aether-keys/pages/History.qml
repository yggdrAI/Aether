import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var list: []
    property var saves: []
    property int most: 12
    function load(): void { Api.call("history", null, r => list = r); Api.call("backups", null, r => saves = r); }
    Component.onCompleted: load()
    Connections { target: Store; function onFresh() { root.load(); } }
    Card {
        spacing: 2
        Item { width: parent.width; height: 28; Head { height: 28; text: "Changes" } Chip { anchors.right: parent.right; visible: root.list.length > 0; icon: "undo"; text: "Undo the last one"; onClicked: Store.change("undo", null) } }
        Note { visible: !root.list.length; text: "Nothing has been changed yet." }
        Repeater { model: root.list.slice(0, root.most); Row2 { id: h; required property var modelData; required property int index; x: -8; width: parent.width + 16; clickable: false; symbol: ({ change: "edit", profile: "layers", undo: "undo", restore: "settings_backup_restore" })[modelData.kind] ?? "edit"; title: modelData.note; note: Api.when(modelData.t) + "  ·  " + modelData.profile; Chip { visible: h.index > 0; text: "Back to before this"; onClicked: Store.change("undo", { id: h.modelData.id }) } } }
        Chip { visible: root.list.length > root.most; text: "Show more"; onClicked: root.most += 30 }
    }
    Card {
        spacing: 2
        Item { width: parent.width; height: 28; Head { height: 28; text: "Backups" } Row { anchors.right: parent.right; spacing: 6; Chip { icon: "folder_open"; text: "Open the folder"; onClicked: Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/.local/share/aether-keys/backups"]) } Chip { icon: "save"; text: "Back up now"; onClicked: Api.act("backup", null, r => { root.saves = r.list; Nav.say("Backed up"); }) } } }
        Note { text: "Copies of your Hyprland files, Aether Keys's settings and the shortcut files of the applications it can change. One is made by itself before a change whenever those files are different from the last copy; the latest 25 of those are kept, and all you make yourself."; color: Theme.textFaint; bottomPadding: 4 }
        Repeater { model: root.saves; Row2 { id: b; required property var modelData; x: -8; width: parent.width + 16; clickable: false; symbol: modelData.auto ? "schedule" : "save"; title: Api.when(modelData.t); note: modelData.note + "  ·  " + modelData.count + " files"; Chip { icon: "settings_backup_restore"; text: "Look and restore"; onClicked: Api.act("backup.look", { id: b.modelData.id }, r => Nav.backup = r) } } }
    }
}
