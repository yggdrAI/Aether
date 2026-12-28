import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.components
import qs.engine
import qs.render

// Side panel: large preview, details and options of the selected wallpaper
Page {
    id: root
    readonly property string path: Nav.selected
    readonly property var item: Library.byPath[path] ?? null
    readonly property string display: Nav.display === "*" ? "" : Nav.display // options for one display only
    readonly property var opt: { Config.c; return Engine.options(path, display); }
    readonly property var screen_: Quickshell.screens.find(s => s.name === (display || Engine.monitor)) ?? Quickshell.screens[0]
    readonly property bool trying: Engine.preview[Engine.monitor] !== undefined
    readonly property bool movable: item && item.kind !== "shader" && !["fill", "stretch"].includes(opt.fit)
    function put(name: string, value: var): void { Engine.setOption(path, display, name, value); }
    function show(): void { if (item) view.load(item, opt); else view.unload(); }
    onItemChanged: show()
    onOptChanged: show()
    onPathChanged: { bin.armed = false; if (trying) Engine.setPreview(Engine.monitor, path); }
    Component.onCompleted: show()

    Rectangle {
        width: parent.width; height: Math.round(width * root.screen_.height / root.screen_.width); radius: 14; color: "#0a0a0b"; clip: true
        border { width: 1; color: Theme.border }
        Content { id: view; anchors { fill: parent; margins: 1 } raw: true; dpr: root.screen_.devicePixelRatio; unit: width / root.screen_.width }
        MouseArea {
            anchors.fill: parent; enabled: root.movable; cursorShape: enabled ? Qt.SizeAllCursor : Qt.ArrowCursor; preventStealing: true
            property point at; property real ox; property real oy
            onPressed: e => { at = Qt.point(e.x, e.y); ox = root.opt.x; oy = root.opt.y; }
            onPositionChanged: e => {
                const dx = view.width - view.pw, dy = view.height - view.ph, lim = v => Math.round(Math.max(0, Math.min(1, v)) * 1000) / 1000;
                const nx = Math.abs(dx) > 1 ? lim(ox + (e.x - at.x) / dx) : ox, ny = Math.abs(dy) > 1 ? lim(oy + (e.y - at.y) / dy) : oy;
                Config.edit(c => { const k = root.display ? `${root.display}|${root.path}` : root.path; c.wallpapers[k] = Object.assign({}, c.wallpapers[k], { x: nx, y: ny }); });
            }
        }
    }
    Column {
        width: parent.width; spacing: 3
        Label { width: parent.width; text: root.item?.name ?? "Nothing selected"; font { pixelSize: 16; weight: Font.DemiBold } }
        Label {
            width: parent.width; color: Theme.textMuted; font.pixelSize: 12; wrapMode: Text.Wrap; visible: root.item !== null
            text: {
                const i = root.item; if (!i) return "";
                const size = i.size > 1e6 ? (i.size / 1e6).toFixed(1) + " MB" : Math.ceil(i.size / 1e3) + " KB";
                return [i.kind === "shader" ? "Any resolution" : `${i.w} × ${i.h}`, i.fmt, size, i.kind === "video" ? `${Math.round(i.fps)} fps` : "", i.kind === "video" ? `${Math.round(i.dur)} s` : "", i.category].filter(x => x).join("  ·  ");
            }
        }
        Row { spacing: 5; topPadding: 6; visible: (root.item?.colours.length ?? 0) > 0; Repeater { model: root.item?.colours ?? []; Rectangle { required property string modelData; width: 22; height: 10; radius: 5; color: modelData; border { width: 1; color: Theme.border } } } }
        Label { visible: root.item !== null && Library.converting === root.path; text: "Making a lighter copy for playback…"; color: Theme.textFaint; font.pixelSize: 11 }
    }
    Flow {
        width: parent.width; spacing: 6; visible: root.item !== null
        Chip { text: root.trying ? "Keep it" : "Apply"; icon: "check"; on: true; onClicked: { Nav.apply({ type: "wallpaper", id: root.path }); Engine.setPreview(Engine.monitor, ""); } }
        Chip { text: root.trying ? "Go back" : "Try on desktop"; icon: root.trying ? "undo" : "visibility"; onClicked: Engine.setPreview(Engine.monitor, root.trying ? "" : root.path) }
        Chip { icon: "favorite"; on: Config.c.favourites.includes(root.path); onClicked: Engine.toggle("favourites", root.path) }
    }
    Column {
        width: parent.width; spacing: 8; visible: root.item !== null && root.item.kind !== "shader"
        Label { text: root.display ? `Size on ${root.display}` : "Size"; color: Theme.textMuted; font.pixelSize: 12 }
        Choice { width: parent.width; options: [["fill", "Fill"], ["crop", "Crop"], ["fit", "Fit"], ["stretch", "Stretch"], ["center", "Center"]]; value: root.opt.fit; onPicked: v => root.put("fit", v) }
        Range { width: parent.width; visible: root.movable; label: "Zoom"; from: 0.25; to: 3; step: 0.05; value: root.opt.zoom; onMoved: v => root.put("zoom", v) }
        Label { visible: root.movable; width: parent.width; text: "Drag the preview to position it"; color: Theme.textFaint; font.pixelSize: 11 }
    }
    Column {
        width: parent.width; spacing: 8; visible: root.item !== null && root.item.kind !== "image"
        Range { width: parent.width; label: "Speed"; from: 0.25; to: 2; step: 0.05; value: root.opt.speed; text: value.toFixed(2) + "×"; onMoved: v => root.put("speed", v) }
        Range { width: parent.width; visible: root.item?.sound ?? false; label: Config.c.mute ? "Volume (all sound is muted)" : "Volume"; value: root.opt.volume; onMoved: v => { root.put("volume", v); if (v > 0 && Config.c.mute) Config.edit(c => { c.mute = false; }); } }
        Line { visible: root.item?.kind === "video"; title: "Blend the loop"; note: "Fades the end into the start, for clips that jump"; Toggle { on: root.opt.smooth; onToggled: root.put("smooth", !root.opt.smooth) } }
    }
    Column {
        width: parent.width; spacing: 8; visible: root.item !== null
        Label { text: "Collections"; color: Theme.textMuted; font.pixelSize: 12 }
        Flow {
            width: parent.width; spacing: 6
            Repeater {
                model: Config.c.collections
                Chip { required property var modelData; text: modelData.name; on: modelData.items.includes(root.path); onClicked: Config.edit(c => { const k = c.collections.find(x => x.id === modelData.id); k.items = k.items.includes(root.path) ? k.items.filter(p => p !== root.path) : [...k.items, root.path]; }) }
            }
            Chip { icon: "add"; text: "New"; onClicked: { const id = Engine.uid(); Config.edit(c => { c.collections.push({ id, name: "New collection", fav: false, items: [root.path] }); }); Nav.go("collections"); Nav.collection = id; } }
        }
        Line { title: "Skip in slideshows"; Toggle { on: Config.c.excluded.includes(root.path); onToggled: Engine.toggle("excluded", root.path) } }
        Flow {
            width: parent.width; spacing: 6
            Chip { text: "Reset options"; onClicked: Engine.clearOptions(root.path) }
            Chip { text: "Show file"; onClicked: Quickshell.execDetached(["xdg-open", root.path.replace(/\/[^/]*$/, "")]) }
            Chip { id: bin; property bool armed: false; danger: true; text: armed ? "Press again to confirm" : "Move to trash"; onClicked: { if (armed) { Library.trash(root.path); Nav.selected = ""; } armed = !armed; } Timer { running: bin.armed; interval: 3000; onTriggered: bin.armed = false } }
        }
    }
}
