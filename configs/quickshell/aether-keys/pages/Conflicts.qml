import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    component Kind: Card {
        id: k
        property var kinds: []
        property string name
        property string about
        property bool open: true
        readonly property var rows: Store.conflicts.filter(c => kinds.includes(c.kind))
        visible: rows.length > 0; spacing: 4
        Item { width: parent.width; height: 28; Head { height: 28; text: k.name + "  " + k.rows.length } Chip { anchors.right: parent.right; icon: k.open ? "expand_less" : "expand_more"; onClicked: k.open = !k.open } }
        Note { text: k.about; color: Theme.textFaint; bottomPadding: 4 }
        Repeater {
            model: k.open ? k.rows : []
            Column {
                id: c
                required property var modelData
                property bool open: k.kinds.includes("clash")
                width: parent.width
                Row2 { x: -8; width: parent.width + 16; symbol: ({ clash: "error", broken: "link_off", waiting: "hourglass_empty", note: "info", taken: "block", same: "content_copy" })[c.modelData.kind]; title: c.modelData.title; note: c.modelData.text; onClicked: c.open = !c.open; Icon { height: 28; name: c.open ? "expand_less" : "expand_more"; color: Theme.textFaint } }
                Column { visible: c.open; x: 40; width: parent.width - 40; spacing: 2; bottomPadding: 8
                    Repeater { model: c.open ? c.modelData.ids : []
                        Row2 { id: one; required property string modelData; readonly property var it: Store.byId[modelData] ?? null; visible: !!it; height: 44; title: it?.name ?? ""; note: [it?.appName, it?.file ? it.file.split("/").pop() + ", line " + it.line : it?.handler].filter(x => x).join("  ·  "); onClicked: Nav.open(modelData)
                            Combo { anchors.verticalCenter: parent.verticalCenter; caps: one.it?.caps ?? []; most: 1; size: 22 }
                            Chip { visible: !!one.it?.editable && one.it.state !== "waiting"; icon: "edit"; text: "Change"; onClicked: Nav.edit = { mode: "edit", item: one.it } }
                            Chip { visible: !!one.it?.editable && one.it.on; icon: "keyboard_off"; text: "Turn off"; onClicked: Store.change("change", { id: one.modelData, off: true }) } } } }
            }
        }
    }
    Card { visible: Store.ready && !Store.conflicts.some(c => c.kind === "clash" || c.kind === "broken"); Row { spacing: 10; Icon { height: 24; name: "check_circle"; size: 20; color: Theme.accent } Label { height: 24; text: "No conflicts and nothing broken" } } }
    Kind { kinds: ["clash"]; name: "Conflicts"; about: "One combination does more than one thing. Turn one off or give it other keys." }
    Kind { kinds: ["broken"]; name: "Not working"; about: "These are set, but cannot do their job." }
    Kind { kinds: ["waiting"]; name: "Changes without their original"; about: "The configuration file has changed since." }
    Kind { kinds: ["note"]; name: "Good to know"; about: "Overlaps that can be on purpose." }
    Kind { kinds: ["taken"]; name: "Taken from applications"; about: "The desktop gets keys first, so these never reach the app. That is only a problem if you miss them there." }
    Kind { kinds: ["same"]; name: "Several keys for the same thing"; about: "Nothing wrong with that. If you need free keys, here are some."; open: false }
}
