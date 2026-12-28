import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.components

// How new windows open: ~/.config/aether-shell/windows.json, read by ~/.config/hypr/config/aether-float.lua
Page {
    id: root
    readonly property var base: ({ open: "float", place: "centre", width: 60, height: 70, step: 34, remember: true, click: true, tile: "", max: "" })
    property var c: base
    readonly property var running: [...new Set(Hyprland.toplevels.values.map(w => w.lastIpcObject?.class ?? "").filter(n => n && n !== "aether-wall"))].sort()
    function put(key: string, v: var): void { c = Object.assign({}, c, { [key]: v }); save.restart(); }
    function names(key: string): var { return c[key].split(",").map(s => s.trim()).filter(s => s); }
    function flip(key: string, app: string): void { const l = names(key); put(key, (l.includes(app) ? l.filter(a => a !== app) : [...l, app]).join(", ")); }
    Component.onCompleted: { file.text(); Hyprland.refreshToplevels(); }
    Timer { id: save; interval: 200; onTriggered: { file.setText(JSON.stringify(root.c, null, 2) + "\n"); tell.restart(); } }
    Timer { id: tell; interval: 120; onTriggered: Hyprland.dispatch("function() AetherPlace.load() end") }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/aether-shell/windows.json"
        blockLoading: true; printErrors: false; atomicWrites: true
        onLoaded: try { const o = JSON.parse(text()), n = Object.assign({}, root.base); for (const k in n) if (typeof o[k] === typeof n[k]) n[k] = o[k]; root.c = n; } catch (e) {}
    }
    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Hint: Label { width: parent?.width ?? 0; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11 }
    component Half: Range { width: (parent.width - 20) / 2 }
    component Apps: Flow {
        id: apps
        property string key
        width: parent.width; spacing: 6
        Repeater {
            model: [...new Set([...root.names(apps.key), ...root.running])]
            Chip { required property string modelData; text: modelData; on: root.names(apps.key).includes(modelData); onClicked: root.flip(apps.key, modelData) }
        }
        Field { width: 190; icon: "add"; hint: "Another app's class"; onDone: t => { t = t.trim(); if (t && !root.names(apps.key).includes(t)) root.flip(apps.key, t); } }
    }

    Card {
        Head { text: "New windows" }
        Choice { width: parent.width; options: [["float", "Open freely"], ["tile", "Tile automatically"]]; value: root.c.open; onPicked: v => root.put("open", v) }
        Hint { text: root.c.open === "float" ? "Each app opens in a window of its own. Nothing that is open moves or changes size. Snap and tile whenever you like: Super+Z, Super+Alt+arrows, Super+Alt+T." : "Every new window shares the screen with the ones that are open." }
        Line { title: "Click to focus"; note: "Off: the window under the pointer gets the keyboard without a click"; Toggle { on: root.c.click; onToggled: root.put("click", !on) } }
    }
    Card {
        Head { text: "Size and place" }
        Choice { width: parent.width; options: [["centre", "Centre, slightly apart"], ["exact", "Exactly in the centre"], ["pointer", "At the pointer"]]; value: root.c.place; onPicked: v => root.put("place", v) }
        Flow {
            width: parent.width; spacing: 20
            Half { label: "Width"; from: 25; to: 95; step: 1; value: root.c.width; text: Math.round(value) + "%"; onMoved: v => root.put("width", v) }
            Half { label: "Height"; from: 25; to: 95; step: 1; value: root.c.height; text: Math.round(value) + "%"; onMoved: v => root.put("height", v) }
            Half { visible: root.c.place !== "exact"; label: "Distance between windows"; from: 0; to: 80; step: 2; value: root.c.step; text: Math.round(value) + " px"; onMoved: v => root.put("step", v) }
        }
        Hint { text: "Width and height are for apps that do not ask for a size. Dialogs and small tools keep their own." }
        Line { title: "Remember the size of each app"; note: "The size you last gave it, not the snapped one"; Toggle { on: root.c.remember; onToggled: root.put("remember", !on) } }
        Chip { visible: root.c.remember; icon: "restart_alt"; text: "Forget all sizes"; onClicked: Hyprland.dispatch("function() AetherPlace.forget() end") }
    }
    Card {
        Head { text: "Open maximised" }
        Apps { key: "max" }
    }
    Card {
        visible: root.c.open === "float"
        Head { text: "Always tiled" }
        Hint { text: "These apps share the screen as before, even when everything else opens freely." }
        Apps { key: "tile" }
    }
    Chip { icon: "restart_alt"; text: "Everything back to normal"; onClicked: { root.c = root.base; save.restart(); } }
}
