import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

// Arrange the dock. Every change is in the real dock at once.
Page {
    id: root
    readonly property var d: Store.layout.dock
    property string sel: ""
    property int from: -1
    property int over: -1
    readonly property var folder: d.folders[sel] ?? null
    readonly property bool gap: sel.startsWith("separator-")
    interactive: from < 0
    function info(id: string): var {
        if (d.folders[id]) return { name: d.folders[id].name, icon: d.folders[id].icon || (Store.byId[d.folders[id].apps[0]]?.icon ?? "folder"), there: true };
        const a = Store.byId[id], o = d.items[id] ?? {}; return { name: o.label || a?.name || id, icon: o.icon || a?.icon || "application-x-executable", there: !!a };
    }
    function edit(params: var, text: string): void { Api.act("dock.edit", params, r => { Store.layout = Object.assign({}, Store.layout, { dock: r }); if (text) Nav.say(text); }); }
    function move(a: int, b: int): void { const ids = [...d.pinned]; ids.splice(b, 0, ids.splice(a, 1)[0]); edit({ op: "order", ids }, ""); }
    Note { text: "Drag to rearrange. Click one to change it. Apps that are open but not pinned show in the dock after these, until they close." }
    Card {
        Item {
            id: strip
            readonly property int step: 66
            readonly property int across: Math.max(1, Math.floor(width / step))
            width: parent.width; height: Math.ceil(root.d.pinned.length / across) * 78
            Repeater {
                model: ScriptModel { values: root.d.pinned }
                Item {
                    id: slot
                    required property string modelData
                    required property int index
                    readonly property var i: root.info(modelData)
                    readonly property bool sep: modelData.startsWith("separator-")
                    // Others make room while one is dragged
                    readonly property int spot: root.from < 0 || index === root.from ? index : index > root.from && index <= root.over ? index - 1 : index < root.from && index >= root.over ? index + 1 : index
                    x: drag.active ? x : (spot % strip.across) * strip.step; y: drag.active ? y : Math.floor(spot / strip.across) * 78; width: 60; height: 72; z: drag.active ? 5 : 0
                    Behavior on x { enabled: !drag.active; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: !drag.active; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                    Rectangle { anchors.fill: parent; radius: 14; color: root.sel === slot.modelData ? Theme.surfaceActive : hov.hovered ? Theme.surfaceHover : "transparent" }
                    HoverHandler { id: hov }
                    Rectangle { visible: slot.sep; anchors.centerIn: parent; width: 2; height: 34; radius: 1; color: Theme.borderBright }
                    AppIcon { visible: !slot.sep; anchors.horizontalCenter: parent.horizontalCenter; y: 8; implicitSize: 38; icon: slot.i.icon; opacity: slot.i.there ? 1 : 0.35 }
                    Rectangle { visible: !!root.d.folders[slot.modelData]; x: 38; y: 32; width: 18; height: 18; radius: 9; color: Theme.accent; Icon { anchors.centerIn: parent; name: "folder"; size: 11; fill: 1; color: Theme.accentInk } }
                    Label { visible: !slot.sep; x: 2; y: 50; width: 56; horizontalAlignment: Text.AlignHCenter; text: slot.i.name; font.pixelSize: 10; color: slot.i.there ? Theme.textMuted : Theme.textFaint }
                    TapHandler { onTapped: root.sel = root.sel === slot.modelData ? "" : slot.modelData }
                    DragHandler {
                        id: drag
                        onActiveChanged: { if (active) { root.from = slot.index; root.over = slot.index; } else { const a = root.from, b = root.over; if (a >= 0 && b >= 0 && a !== b) { const ids = [...root.d.pinned]; ids.splice(b, 0, ids.splice(a, 1)[0]); Store.layout = Object.assign({}, Store.layout, { dock: Object.assign({}, root.d, { pinned: ids }) }); root.edit({ op: "order", ids }, ""); } root.from = root.over = -1; slot.x = Qt.binding(() => (slot.spot % strip.across) * strip.step); slot.y = Qt.binding(() => Math.floor(slot.spot / strip.across) * 78); } }
                        onCentroidChanged: if (active) root.over = Math.max(0, Math.min(root.d.pinned.length - 1, Math.floor((slot.y + 36) / 78) * strip.across + Math.max(0, Math.min(strip.across - 1, Math.floor((slot.x + 30) / strip.step)))))
                    }
                }
            }
        }
        Row { spacing: 6; Chip { icon: "add"; text: "Add an app"; onClicked: adding.open = !adding.open } Chip { icon: "vertical_align_center"; text: "Add a separator"; onClicked: root.edit({ op: "separator" }, "Separator added at the end") } Chip { icon: "create_new_folder"; text: "Add a folder"; onClicked: root.edit({ op: "folder", name: "Folder", apps: [] }, "Folder added at the end. Click it to choose its apps.") } }
        AppPicker { id: adding; width: parent.width; exclude: root.d.pinned; onPicked: id => root.edit({ op: "pin", id }, "Pinned") }
    }
    Card {
        visible: root.sel !== "" && root.d.pinned.includes(root.sel)
        Item { width: parent.width; height: 28; Head { text: root.gap ? "Separator" : root.info(root.sel).name } Row { anchors.right: parent.right; spacing: 6
            Chip { icon: "arrow_back"; onClicked: { const i = root.d.pinned.indexOf(root.sel); if (i > 0) root.move(i, i - 1); } } Chip { icon: "arrow_forward"; onClicked: { const i = root.d.pinned.indexOf(root.sel); if (i < root.d.pinned.length - 1) root.move(i, i + 1); } }
            Chip { visible: !root.gap && !root.folder; text: "All settings"; onClicked: Nav.open(root.sel, "look") } Chip { icon: "keep_off"; text: root.folder ? "Dissolve folder" : root.gap ? "Remove" : "Unpin"; onClicked: { root.edit({ op: "unpin", id: root.sel }, root.folder ? "Its apps are back in the dock" : ""); root.sel = ""; } } } }
        Note { visible: !root.gap && !root.info(root.sel).there; text: "Not installed, so the dock does not show it."; color: Theme.textFaint }
        Line { visible: !root.gap; title: root.folder ? "Name" : "Label"; Field { width: 280; text: root.folder ? root.folder.name : root.d.items[root.sel]?.label ?? ""; hint: root.info(root.sel).name; onDone: t => root.edit({ op: "item", id: root.sel, set: { [root.folder ? "name" : "label"]: t.trim() } }, "Saved") } }
        Line { visible: !root.gap; title: "Icon in the dock"; Row { spacing: 6; Chip { icon: "image"; text: "Choose"; onClicked: Nav.iconFor = { id: root.sel, name: root.info(root.sel).name + " in the dock", dock: true } } Chip { visible: !!(root.folder?.icon || root.d.items[root.sel]?.icon); icon: "undo"; onClicked: root.edit({ op: "item", id: root.sel, set: { icon: "" } }, "") } } }
        Line { visible: !root.gap && !root.folder; title: "Extra arguments"; Field { width: 280; text: root.d.items[root.sel]?.args ?? ""; hint: "None"; onDone: t => root.edit({ op: "item", id: root.sel, set: { args: t.trim() } }, "Saved") } }
        Line { visible: !root.gap && !root.folder; title: "Clicking it"; Choice { options: [["", "Shows its window"], ["new", "Always opens a new one"]]; value: root.d.items[root.sel]?.open ?? ""; onPicked: v => root.edit({ op: "item", id: root.sel, set: { open: v } }, "") } }
        Note { visible: !!root.folder; text: "Apps in this folder" }
        AppPicker { visible: !!root.folder; open: !!root.folder; width: parent.width; chosen: root.folder?.apps ?? []; onPicked: id => { const l = root.folder.apps; root.edit({ op: "folder-apps", id: root.sel, apps: l.includes(id) ? l.filter(x => x !== id) : [...l, id] }, ""); } }
    }
}
