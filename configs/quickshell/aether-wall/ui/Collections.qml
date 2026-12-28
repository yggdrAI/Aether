import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Dialogs
import qs.components
import qs.engine

Item {
    id: root
    readonly property var open: Config.c.collections.find(c => c.id === Nav.collection) ?? null
    function change(id: string, fn: var): void { Config.edit(c => fn(c.collections.find(x => x.id === id))); }

    Item {
        anchors.fill: parent; visible: root.open === null
        Row {
            id: bar
            spacing: 6
            Chip { icon: "add"; text: "New collection"; onClicked: { const id = Engine.uid(); Config.edit(c => { c.collections.push({ id, name: "New collection", fav: false, items: [] }); }); Nav.collection = id; } }
            Chip { icon: "download"; text: "Import"; onClicked: { files.fileMode = FileDialog.OpenFile; files.open(); } }
            Chip { icon: "upload"; text: "Export all"; enabled: Config.c.collections.length > 0; onClicked: { files.fileMode = FileDialog.SaveFile; files.open(); } }
        }
        GridView {
            id: grid
            anchors { fill: parent; topMargin: 42 } clip: true; boundsBehavior: Flickable.StopAtBounds
            readonly property int columns: Math.max(2, Math.floor(width / 250))
            cellWidth: Math.floor(width / columns); cellHeight: 190
            model: ScriptModel { objectProp: "id"; values: [...Config.c.collections].sort((a, b) => (b.fav ? 1 : 0) - (a.fav ? 1 : 0) || Config.c.collections.indexOf(a) - Config.c.collections.indexOf(b)) }
            delegate: Item {
                id: tile
                required property var modelData
                readonly property var items: modelData.items.map(p => Library.byPath[p]).filter(i => i)
                width: grid.cellWidth; height: 190
                Rectangle {
                    anchors { fill: parent; rightMargin: 10; bottomMargin: 10 } radius: 16; color: mouse.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border }
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.collection = tile.modelData.id }
                    Row {
                        x: 8; y: 8; spacing: 4
                        Cover { width: (tile.width - 30) * 0.66; height: 124; item: tile.items[0] ?? null }
                        Column { spacing: 4; Cover { width: (tile.width - 30) * 0.34; height: 60; item: tile.items[1] ?? null } Cover { width: (tile.width - 30) * 0.34; height: 60; item: tile.items[2] ?? null } }
                    }
                    Label { x: 14; y: 138; height: 36; width: parent.width - 90; text: tile.modelData.name; font.weight: Font.DemiBold }
                    Label { anchors { right: parent.right; rightMargin: 42 } y: 138; height: 36; text: tile.items.length; color: Theme.textFaint }
                    Chip { anchors { right: parent.right; rightMargin: 8 } y: 142; icon: "favorite"; on: tile.modelData.fav; onClicked: root.change(tile.modelData.id, k => { k.fav = !k.fav; }) }
                }
            }
        }
        Label { anchors.centerIn: parent; visible: !Config.c.collections.length; text: "Group wallpapers to use them together, or as a slideshow"; color: Theme.textFaint }
    }
    Item {
        anchors.fill: parent; visible: root.open !== null
        Chip { icon: "arrow_back"; onClicked: Nav.collection = "" }
        Field { x: 40; y: -2; width: 240; bare: true; text: root.open?.name ?? ""; onDone: t => { if (t.trim()) root.change(Nav.collection, k => { k.name = t.trim(); }); } }
        Row {
            anchors.right: parent.right; spacing: 6
            Chip { icon: "check"; text: "Apply as slideshow"; on: true; enabled: (root.open?.items.length ?? 0) > 0; onClicked: Nav.apply({ type: "collection", id: Nav.collection }) }
            Chip { icon: "slideshow"; text: "New slideshow"; onClicked: { const o = root.open; Config.edit(c => { c.slideshows.unshift({ id: Engine.uid(), name: o.name, from: { kind: "collection", value: o.id }, minutes: c.slideshow.minutes, order: c.slideshow.order, exclude: [] }); }); Nav.go("slideshows"); } }
            Chip { icon: "add"; text: "Add"; onClicked: Nav.ask(src => root.change(Nav.collection, k => { if (!k.items.includes(src.id)) k.items.push(src.id); }), false) }
            Chip {
                id: del
                property bool armed: false
                danger: true; icon: "delete"; text: armed ? "Delete?" : ""
                onClicked: { if (!armed) { armed = true; return; } armed = false; const id = Nav.collection; Nav.collection = ""; Config.edit(c => { c.collections = c.collections.filter(x => x.id !== id); }); }
                Timer { running: del.armed; interval: 3000; onTriggered: del.armed = false }
            }
        }
        Gallery { anchors { fill: parent; topMargin: 42 } paths: (root.open?.items ?? []).filter(p => Library.byPath[p]); empty: "Empty. Press Add, or pick this collection in the side panel of any wallpaper." }
    }
    FileDialog {
        id: files
        title: "Choose wallpaper collections file"; nameFilters: ["Collections (*.json)"]; defaultSuffix: "json"
        currentFolder: Library.url(Config.home)
        onAccepted: { const p = Library.local(selectedFile.toString()); Library.say(fileMode === FileDialog.SaveFile ? Engine.exportCollections(p) : Engine.importCollections(p)); }
    }
}
