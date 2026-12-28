import QtQuick
import Quickshell
import qs.components
import qs.core

// All about the chosen shortcut
Rectangle {
    id: root
    property var item: ({})
    radius: 18; color: Theme.surface; border { width: 1; color: Theme.border }
    readonly property bool own: item.state === "custom"
    readonly property var issues: Store.conflicts.filter(c => c.ids.includes(item.id) && c.kind !== "same")
    Flickable {
        id: view
        anchors { fill: parent; margins: 18 } contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width; spacing: 12
            Item { width: parent.width; height: title.height
                Label { id: title; width: parent.width - 34; wrapMode: Text.Wrap; elide: Text.ElideNone; text: root.item.name ?? ""; textFormat: Text.PlainText; font { family: "Inter Display"; pixelSize: 18; weight: Font.DemiBold } }
                Chip { anchors.right: parent.right; icon: "close"; onClicked: Nav.sel = "" } }
            Combo { caps: root.item.caps ?? []; size: Math.max(20, Math.min(36, 620 / Math.max(12, (root.item.say ?? "").length))); most: 1; faint: !root.item.on }
            Label { visible: (root.item.caps?.length ?? 0) > 1; width: parent.width; wrapMode: Text.Wrap; text: "Also " + (root.item.say ?? "").split(" or ").slice(1).join(", "); color: Theme.textMuted; font.pixelSize: 12 }
            Note { visible: !!root.item.wasSay; text: "Originally " + (root.item.wasSay ?? "") }
            Note { visible: text !== ""; text: root.item.desc ?? "" }
            Repeater { model: root.issues; Rectangle { id: warn; required property var modelData; width: col.width; height: w.height + 18; radius: 10; color: Qt.alpha(Theme.red, warn.modelData.kind === "clash" || warn.modelData.kind === "broken" ? 0.13 : 0); border { width: 1; color: warn.modelData.kind === "clash" || warn.modelData.kind === "broken" ? Qt.alpha(Theme.red, 0.5) : Theme.border } Note { id: w; x: 10; y: 9; width: parent.width - 20; color: Theme.text; text: warn.modelData.kind === "broken" || warn.modelData.kind === "waiting" ? warn.modelData.text : warn.modelData.title + ". " + warn.modelData.text } } }
            Flow {
                width: parent.width; spacing: 6; visible: !!root.item.editable
                Chip { icon: "edit"; text: "Edit"; on: true; onClicked: Nav.edit = { mode: "edit", item: root.item } }
                Chip { visible: root.item.state !== "waiting"; icon: root.item.on ? "keyboard_off" : "keyboard"; text: root.item.on ? "Turn off" : "Turn on"; onClicked: Store.change("change", { id: root.item.id, off: root.item.on }, null, (e, info) => Nav.say(e, true)) }
                Chip { visible: root.item.src === "hypr" && root.item.state !== "waiting"; icon: "add"; text: "Add more keys"; onClicked: Nav.edit = { mode: "copy", item: root.item } }
                Chip { visible: ["changed", "off"].includes(root.item.state); icon: "undo"; text: "Restore original"; onClicked: Store.change("restore", { id: root.item.id }) }
                Chip { visible: root.own || root.item.state === "waiting"; danger: true; icon: "delete"; text: "Delete"; onClicked: Store.change("delete", { id: root.item.id }) }
            }
            Rectangle { width: parent.width; height: 1; color: Theme.border }
            component Bit: Column { property string title; property string text; property bool aether: false; visible: text !== ""; width: col.width; spacing: 2; Label { text: parent.title; color: Theme.textFaint; font.pixelSize: 11 }
                TextEdit { width: parent.width; text: parent.text; textFormat: TextEdit.PlainText; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere; color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk; font { family: parent.aether ? "monospace" : Theme.font; pixelSize: 12 } } }
            Bit { title: "What it runs"; text: root.item.src === "app" ? "" : root.item.code ?? ""; aether: true }
            Bit { title: "Name inside the application"; text: root.item.src === "app" && !/^\d+$/.test(root.item.code) ? root.item.code : ""; aether: true }
            Bit { title: "Handled by"; text: root.item.handler ?? "" }
            Bit { title: "Category"; text: root.item.cat ?? "" }
            Bit { title: "Options"; text: Object.keys(root.item.opts ?? {}).map(o => ({ locked: "Works on the lock screen", repeating: "Repeats while held", release: "Fires when released", long_press: "Fires after a long press", non_consuming: "The app gets the keys too", ignore_mods: "Ignores extra modifiers", dont_inhibit: "Always on", transparent: "Passes through" })[o] ?? o).join("\n") }
            Bit { title: "Changed"; text: root.item.time ? Api.when(root.item.time) : "" }
            Bit { title: root.item.editable ? "Where it is saved" : "Why it is locked"; text: root.item.src === "hypr" ? "" : root.item.how ?? "" }
            Bit { title: "Set in"; text: root.item.file ? root.item.file + ", line " + root.item.line : root.own ? "~/.config/aether-keys/changes.lua" : ""; aether: true }
            Row { spacing: 6
                Chip { visible: !!root.item.file; icon: "description"; text: "Open the file"; onClicked: Quickshell.execDetached(["xdg-open", root.item.file.replace("~", Quickshell.env("HOME"))]) }
                Chip { icon: "content_copy"; text: "Copy keys"; onClicked: { Quickshell.execDetached(["wl-copy", "--", root.item.say]); Nav.say("Copied: " + root.item.say); } } }
        }
        Scroll { view: view }
    }
}
