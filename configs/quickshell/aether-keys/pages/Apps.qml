import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var apps: []
    property var silent: []
    Component.onCompleted: load()
    function load(): void { Api.call("programs", null, r => { apps = r.apps; silent = r.silent; }); }
    Connections { target: Store; function onFresh() { root.load(); } }
    component Group: Card {
        id: g
        property string name
        property string about
        property var rows: []
        visible: rows.length > 0; spacing: 2
        Head { text: g.name }
        Note { text: g.about; color: Theme.textFaint; bottomPadding: 4 }
        Repeater {
            model: g.rows
            Column {
                id: a
                required property var modelData
                property bool open: false
                width: parent.width
                Row2 { x: -8; width: parent.width + 16; icon: a.modelData.icon; title: a.modelData.name; note: a.modelData.source; onClicked: a.open = !a.open
                    Tag { anchors.verticalCenter: parent.verticalCenter; visible: a.modelData.changed > 0; strong: true; tint: Theme.accent; text: a.modelData.changed + " changed" }
                    Icon { height: 28; name: a.modelData.editable ? "edit" : "lock"; size: 16; color: Theme.textFaint }
                    Chip { icon: "keyboard"; text: a.modelData.count; onClicked: { Nav.show("all", ""); Nav.app = a.modelData.id; } } Icon { height: 28; name: a.open ? "expand_less" : "expand_more"; color: Theme.textFaint } }
                Column { visible: a.open; x: 40; width: parent.width - 40; spacing: 8; bottomPadding: 10; Note { text: a.modelData.how }
                    Row { spacing: 6; Chip { icon: "keyboard"; text: "Show its shortcuts"; onClicked: { Nav.show("all", ""); Nav.app = a.modelData.id; } } Chip { visible: a.modelData.link !== ""; icon: "open_in_new"; text: "Open its shortcut settings"; onClicked: Quickshell.execDetached(["brave", a.modelData.link]) } Chip { visible: a.modelData.link === ""; icon: "open_in_new"; text: "Open " + a.modelData.name; onClicked: DesktopEntries.byId(a.modelData.desktop)?.execute() } } }
            }
        }
    }
    Group { name: "Can be changed here"; about: "These have a documented file for shortcuts. Aether Keys writes only there, after a backup."; rows: root.apps.filter(a => a.editable) }
    Group { name: "For looking up"; about: "These show what they use, but only the app itself can change it."; rows: root.apps.filter(a => !a.editable) }
    Card {
        visible: root.silent.length > 0
        Head { text: "Do not tell" }
        Note { text: "These have no list Aether Keys could read. If they have shortcuts, they are in the app's own settings or help. You can still make a shortcut that opens them."; color: Theme.textFaint }
        Flow { width: parent.width; spacing: 6
            Repeater { model: root.silent; Rectangle { id: s; required property var modelData; width: r.implicitWidth + 20; height: 32; radius: 10; color: t.containsMouse ? Theme.surfaceHover : "transparent"; border { width: 1; color: Theme.border }
                Row { id: r; x: 10; spacing: 8; AppIcon { anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; icon: s.modelData.icon } Label { height: 32; text: s.modelData.name; font.pixelSize: 12 } } MouseArea { id: t; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.edit = { mode: "new", type: "app", params: { id: s.modelData.id } } } } } }
    }
}
