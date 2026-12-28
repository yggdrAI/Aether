import QtQuick
import qs.components
import qs.core
import qs.ui

// Arrange the application launcher. Nothing here uninstalls anything.
Page {
    id: root
    readonly property var l: Store.layout.launcher
    property string sel: ""
    readonly property var group: [...l.groups, ...l.folders].find(g => g.id === sel) ?? null
    readonly property var inFolder: l.folders.flatMap ? [].concat(...l.folders.map(f => f.apps)) : []
    readonly property var order: { const vis = Store.apps.filter(a => a.visible && !a.hidden && !inFolder.includes(a.id)), at = id => { const i = l.order.indexOf(id); return i < 0 ? 1e6 : i; }; return vis.sort((a, b) => at(a.id) - at(b.id) || a.name.localeCompare(b.name)); }
    readonly property var gone: Store.apps.filter(a => a.hidden || !a.visible && !a.disabled)
    property string held: ""
    function edit(params: var, text: string): void { Api.act("launcher.edit", params, r => { Store.layout = Object.assign({}, Store.layout, { launcher: r }); if (text) Nav.say(text); }); }
    function put(a: string, b: string): void { const ids = order.map(x => x.id).filter(x => x !== a); ids.splice(order.findIndex(x => x.id === b), 0, a); held = ""; edit({ op: "order", ids }, ""); }
    Card {
        Item { width: parent.width; height: 28; Head { text: "Categories" } Row { anchors.right: parent.right; spacing: 6; Chip { visible: !root.l.groups.length; icon: "auto_awesome"; text: "Start with common ones"; onClicked: Api.act("launcher.starter", null, r => Store.layout = Object.assign({}, Store.layout, { launcher: r })) } } }
        Note { text: "Shown as tabs in the launcher. An app can be in several."; color: Theme.textFaint }
        Flow { width: parent.width; spacing: 6; Repeater { model: root.l.groups; Chip { required property var modelData; icon: modelData.icon; text: `${modelData.name}  ${modelData.apps.length}`; on: root.sel === modelData.id; onClicked: root.sel = on ? "" : modelData.id } } }
        Field { width: 260; icon: "add"; hint: "New category"; onDone: t => { if (t.trim()) root.edit({ op: "group", name: t }, "Category added"); } }
    }
    Card {
        Head { text: "Folders" }
        Note { text: "One tile that opens to several apps. An app is in one folder at most."; color: Theme.textFaint }
        Flow { width: parent.width; spacing: 6; Repeater { model: root.l.folders; Chip { required property var modelData; icon: "folder"; text: `${modelData.name}  ${modelData.apps.length}`; on: root.sel === modelData.id; onClicked: root.sel = on ? "" : modelData.id } } }
        Field { width: 260; icon: "create_new_folder"; hint: "New folder"; onDone: t => { if (t.trim()) root.edit({ op: "folder", name: t }, "Folder added"); } }
    }
    Card {
        visible: !!root.group
        Item { width: parent.width; height: 28; Head { text: root.group?.name ?? "" } Row { anchors.right: parent.right; spacing: 6; Chip { visible: root.sel.startsWith("group"); icon: "arrow_back"; onClicked: root.edit({ op: "move", id: root.sel, by: -1 }, "") } Chip { visible: root.sel.startsWith("group"); icon: "arrow_forward"; onClicked: root.edit({ op: "move", id: root.sel, by: 1 }, "") } Chip { danger: true; icon: "delete"; text: "Delete"; onClicked: { root.edit({ op: "delete", id: root.sel }, "Deleted. Its apps are still in the launcher."); root.sel = ""; } } } }
        Line { title: "Name"; Field { width: 240; text: root.group?.name ?? ""; onDone: t => root.edit({ op: "edit", id: root.sel, name: t }, "Saved") } }
        Flow { visible: root.sel.startsWith("group"); width: parent.width; spacing: 6; Repeater { model: ["code", "sports_esports", "play_circle", "language", "work", "settings", "handyman", "person", "category", "star", "school", "palette", "chat", "science", "home", "music_note"]; Chip { required property string modelData; icon: modelData; implicitWidth: 30; implicitHeight: 30; on: root.group?.icon === modelData; onClicked: root.edit({ op: "edit", id: root.sel, icon: modelData }, "") } } }
        AppPicker { open: !!root.group; width: parent.width; chosen: root.group?.apps ?? []; onPicked: id => root.edit({ op: "edit", id: root.sel, [root.group.apps.includes(id) ? "remove" : "add"]: id }, "") }
    }
    Card {
        Head { text: "Favourites" }
        Note { text: "Shown first."; color: Theme.textFaint }
        AppPicker { open: true; width: parent.width; chosen: root.l.favourites; onPicked: id => root.edit({ op: "list", name: "favourites", id, on: !root.l.favourites.includes(id) }, "") }
        Line { title: "Show recently used apps"; Toggle { on: root.l.recent; onToggled: root.edit({ op: "recent", on: !on }, "") } }
    }
    Card {
        Item { width: parent.width; height: 28; Head { text: "Order" } Chip { anchors.right: parent.right; visible: root.l.order.length > 0; icon: "sort_by_alpha"; text: "Back to A to Z"; onClicked: root.edit({ op: "reset-order" }, "") } }
        Note { text: root.held ? `Now click where “${Store.byId[root.held]?.name}” should go.` : "Click an app, then click the place it should take."; color: root.held ? Theme.text : Theme.textFaint }
        Flow { width: parent.width; spacing: 4; Repeater { model: root.order; Rectangle { id: o; required property var modelData; width: 88; height: 78; radius: 12; color: root.held === modelData.id ? Theme.surfaceActive : ot.containsMouse ? Theme.surfaceHover : "transparent"
            AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 8; implicitSize: 36; icon: o.modelData.icon } Label { x: 4; y: 50; width: 80; horizontalAlignment: Text.AlignHCenter; text: o.modelData.name; textFormat: Text.PlainText; font.pixelSize: 11; color: Theme.textMuted }
            Rectangle { visible: !!root.held && root.held !== o.modelData.id && ot.containsMouse; x: -3; y: 8; width: 2; height: 56; color: Theme.accent }
            MouseArea { id: ot; anchors.fill: parent; hoverEnabled: true; onClicked: root.held === o.modelData.id ? root.held = "" : root.held ? root.put(root.held, o.modelData.id) : root.held = o.modelData.id } } } }
    }
    Card { visible: root.gone.length > 0; spacing: 2; Head { text: `Hidden from the launcher  ·  ${root.gone.length}` } Note { text: "Still installed. Many are helpers that their package hides on purpose."; color: Theme.textFaint } Repeater { model: root.gone; Row2 { id: h; required property var modelData; x: -8; width: parent.width + 16; icon: modelData.icon || "application-x-executable"; title: modelData.name; note: modelData.hidden ? "Hidden by you" : "Hidden by its package"; onClicked: Nav.open(modelData.id, "look"); Chip { icon: "visibility"; text: "Show"; onClicked: { Api.act("show", { id: h.modelData.id, where: "launcher", on: true }, () => Api.act("show", { id: h.modelData.id, where: "search", on: true })); } } } } }
}
