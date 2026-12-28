import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    component Stat: Rectangle {
        id: st
        property string name
        property int value: 0
        property string icon
        property bool warn: false
        signal go()
        width: (parent.width - 3 * 10) / 4; height: 76; radius: 16
        color: tap.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: warn && value ? Qt.alpha(Theme.red, 0.6) : Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Label { x: 16; y: 10; height: 32; text: st.value; font { family: "Inter Display"; pixelSize: 26; weight: Font.DemiBold } }
        Label { x: 16; y: 45; text: st.name; color: Theme.textMuted; font.pixelSize: 12 }
        Icon { anchors { right: parent.right; rightMargin: 14; top: parent.top; topMargin: 14 } name: st.icon; size: 20; color: st.warn && st.value ? Theme.red : Theme.textFaint }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: st.go() }
    }
    Repeater { model: Store.trouble; Rectangle { id: bad; required property string modelData; width: parent.width; height: words.height + 20; radius: 12; color: Qt.alpha(Theme.red, 0.12); border { width: 1; color: Qt.alpha(Theme.red, 0.5) } Icon { x: 12; height: parent.height; name: "error"; size: 18; color: Theme.red } Note { id: words; x: 40; y: 10; width: parent.width - 52; text: bad.modelData; color: Theme.text } } }
    Flow {
        width: parent.width; spacing: 10
        Stat { name: "Shortcuts found"; value: Store.stats.all ?? 0; icon: "keyboard"; onGo: Nav.show("all", "") }
        Stat { name: "Can be changed"; value: Store.stats.editable ?? 0; icon: "edit"; onGo: Nav.show("editable", "") }
        Stat { name: "In conflict"; value: Store.stats.clash ?? 0; icon: "error"; warn: true; onGo: Nav.go("conflicts") }
        Stat { name: "Not working"; value: Store.stats.broken ?? 0; icon: "link_off"; warn: true; onGo: Nav.go("conflicts") }
        Stat { name: "Changed in the last 7 days"; value: Store.stats.recent ?? 0; icon: "update"; onGo: Nav.show("recent", "") }
        Stat { name: "Your own"; value: Store.stats.custom ?? 0; icon: "bolt"; onGo: Nav.show("custom", "") }
        Stat { name: "Turned off"; value: Store.stats.off ?? 0; icon: "keyboard_off"; onGo: Nav.show("off", "") }
        Stat { name: "Same action on several keys"; value: Store.stats.same ?? 0; icon: "content_copy"; onGo: Nav.go("conflicts") }
    }
    Card {
        Item { width: parent.width; height: 28; Head { height: 28; text: "On the desktop" }
            Row { anchors.right: parent.right; spacing: 6; Repeater { model: [["super", "Super"], ["ctrl", "Ctrl"], ["alt", "Alt"], ["shift", "Shift"]]; Chip { required property var modelData; text: modelData[1]; on: board.mods.includes(modelData[0]); onClicked: board.flip(modelData[0]) } } } }
        Board { id: board; width: parent.width; onChosen: (key, item) => { if (item) Nav.open(item.id); else Nav.edit = { mode: "new", keys: [[...["super", "ctrl", "alt", "shift"].filter(m => mods.includes(m)), key].join("+")] }; } }
    }
    Card {
        Head { text: "Categories" }
        Flow {
            width: parent.width; spacing: 8
            Repeater {
                model: Store.cats
                Rectangle {
                    id: c
                    required property string modelData
                    readonly property int count: Store.items.filter(i => i.src !== "app" && i.cat === modelData).length
                    width: (parent.width - 4 * 8) / 5; height: 40; radius: 12; color: t.containsMouse ? Theme.surfaceHover : "transparent"; border { width: 1; color: Theme.border } opacity: count ? 1 : 0.5
                    Icon { x: 12; height: 40; name: Store.icons[c.modelData]; size: 18; color: Theme.textMuted }
                    Label { x: 38; width: parent.width - 74; height: 40; text: c.modelData; font.pixelSize: 12 }
                    Label { anchors { right: parent.right; rightMargin: 12 } height: 40; text: c.count; color: Theme.textFaint; font.pixelSize: 12 }
                    MouseArea { id: t; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.show("desktop", c.modelData) }
                }
            }
        }
    }
}
