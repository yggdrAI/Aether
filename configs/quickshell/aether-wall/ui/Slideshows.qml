import QtQuick
import Quickshell
import qs.components
import qs.engine

Page {
    id: root
    function change(id: string, fn: var): void { Config.edit(c => fn(c.slideshows.find(x => x.id === id))); }
    Row {
        spacing: 6
        Chip { icon: "add"; text: "New slideshow"; onClicked: Config.edit(c => { c.slideshows.unshift({ id: Engine.uid(), name: "New slideshow", from: { kind: "all", value: "" }, minutes: c.slideshow.minutes, order: c.slideshow.order, exclude: [] }); }) }
        Chip { icon: Config.c.slideshow.paused ? "play_arrow" : "pause"; text: Config.c.slideshow.paused ? "Resume all" : "Pause all"; onClicked: Engine.toggleShows() }
        Chip { icon: "skip_previous"; onClicked: Engine.move(-1, false) }
        Chip { icon: "skip_next"; onClicked: Engine.move(1, false) }
    }
    Label { visible: !Config.c.slideshows.length; width: parent.width; height: 120; horizontalAlignment: Text.AlignHCenter; text: "No slideshows yet"; color: Theme.textFaint }
    Repeater {
        model: ScriptModel { objectProp: "id"; values: Config.c.slideshows }
        Card {
            id: card
            required property var modelData
            readonly property var all: Engine.itemsOf(Object.assign({}, modelData, { exclude: [] }))
            readonly property var skipped: modelData.exclude ?? []
            Item {
                width: parent.width; height: 32
                Field { x: -10; width: 260; bare: true; text: card.modelData.name; onDone: t => { if (t.trim()) root.change(card.modelData.id, s => { s.name = t.trim(); }); } }
                Row {
                    anchors.right: parent.right; spacing: 6
                    Chip { icon: "check"; text: "Apply"; on: true; enabled: card.all.length > card.skipped.length; onClicked: Nav.apply({ type: "slideshow", id: card.modelData.id }) }
                    Chip { icon: "delete"; danger: true; onClicked: Config.edit(c => { c.slideshows = c.slideshows.filter(s => s.id !== card.modelData.id); }) }
                }
            }
            Choice {
                width: parent.width; value: `${card.modelData.from.kind}:${card.modelData.from.value}`
                options: [["all:", "Everything"], ["favourites:", "Favourites"], ["kind:image", "Stills"], ["kind:video", "Videos"], ["kind:live", "All moving"], ...Config.c.collections.map(k => ["collection:" + k.id, k.name]), ...Library.categories.map(k => ["category:" + k, k + " folder"])]
                onPicked: v => root.change(card.modelData.id, s => { const i = v.indexOf(":"); s.from = { kind: v.slice(0, i), value: v.slice(i + 1) }; s.exclude = []; })
            }
            Row {
                spacing: 6
                Choice { options: [[1, "1 min"], [5, "5"], [10, "10"], [15, "15"], [30, "30"], [60, "60"]]; value: card.modelData.minutes; onPicked: v => root.change(card.modelData.id, s => { s.minutes = v; }) }
                Field { width: 96; implicitHeight: 28; height: 28; hint: "Custom min"; text: [1, 5, 10, 15, 30, 60].includes(card.modelData.minutes) ? "" : String(card.modelData.minutes); onDone: t => { const n = parseFloat(t); if (n >= 0.1) root.change(card.modelData.id, s => { s.minutes = Math.min(n, 10080); }); } }
                Item { width: 10; height: 1 }
                Choice { options: [["shuffle", "Shuffle"], ["sequential", "In order"]]; value: card.modelData.order; onPicked: v => root.change(card.modelData.id, s => { s.order = v; }) }
            }
            ListView {
                width: parent.width; height: 62; orientation: ListView.Horizontal; spacing: 6; clip: true; model: ScriptModel { values: card.all }
                delegate: Cover {
                    id: pic
                    required property string modelData
                    readonly property bool out: card.skipped.includes(modelData)
                    width: 98; height: 62; radius: 9; item: Library.byPath[modelData] ?? null; opacity: out ? 0.28 : 1
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Icon { anchors.centerIn: parent; visible: pic.out; name: "block"; size: 22; color: "#ffffff" }
                    MouseArea { anchors.fill: parent; onClicked: root.change(card.modelData.id, s => { s.exclude = pic.out ? s.exclude.filter(p => p !== pic.modelData) : [...(s.exclude ?? []), pic.modelData]; }) }
                }
            }
            Label { text: `${card.all.length - card.skipped.length} wallpapers. Click one to leave it out.`; color: Theme.textFaint; font.pixelSize: 11 }
        }
    }
}
