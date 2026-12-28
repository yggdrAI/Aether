import QtQuick
import Quickshell
import qs.components
import qs.engine

Page {
    id: root
    function change(id: string, fn: var): void { Config.edit(c => fn(c.schedules.find(x => x.id === id))); }
    readonly property int now: Engine.minute
    Row {
        spacing: 6
        Chip { icon: "add"; text: "New schedule"; onClicked: Config.edit(c => { const s = c.assign["*:*"] ?? null; c.schedules.unshift({ id: Engine.uid(), name: "Day and night", slots: [["Morning", "sunrise"], ["Afternoon", "12:00"], ["Evening", "sunset-45"], ["Night", "21:30"]].map(x => ({ name: x[0], at: x[1], source: s })) }); }) }
        Label { height: 28; text: `  Today: sunrise ${Sun.clock(Sun.minutes(new Date(), true))}, sunset ${Sun.clock(Sun.minutes(new Date(), false))}`; color: Theme.textFaint; font.pixelSize: 12 }
    }
    Label { visible: !Config.c.schedules.length; width: parent.width; height: 120; horizontalAlignment: Text.AlignHCenter; text: "A schedule changes the wallpaper through the day"; color: Theme.textFaint }
    Repeater {
        model: ScriptModel { objectProp: "id"; values: Config.c.schedules }
        Card {
            id: card
            required property var modelData
            readonly property int current: { root.now; return Engine.slotIndex(modelData, new Date()); }
            Item {
                width: parent.width; height: 32
                Field { x: -10; width: 260; bare: true; text: card.modelData.name; onDone: t => { if (t.trim()) root.change(card.modelData.id, s => { s.name = t.trim(); }); } }
                Row {
                    anchors.right: parent.right; spacing: 6
                    Chip { icon: "check"; text: "Apply"; on: true; onClicked: Nav.apply({ type: "schedule", id: card.modelData.id }) }
                    Chip { icon: "delete"; danger: true; onClicked: Config.edit(c => { c.schedules = c.schedules.filter(s => s.id !== card.modelData.id); }) }
                }
            }
            Item { // the day at a glance
                width: parent.width; height: 14
                Rectangle { y: 5; width: parent.width; height: 4; radius: 2; color: Theme.surfaceHover }
                Repeater { model: card.modelData.slots; Rectangle { required property var modelData; required property int index; readonly property int at: Sun.parse(modelData.at, new Date()); visible: at >= 0; x: parent.width * at / 1440 - 5; y: 2; width: 10; height: 10; radius: 5; color: index === card.current ? Theme.text : Theme.textFaint } }
                Rectangle { x: parent.width * root.now / 1440; width: 2; height: 14; radius: 1; color: Theme.text }
            }
            Repeater {
                model: card.modelData.slots
                Item {
                    id: slot
                    required property var modelData
                    required property int index
                    readonly property int at: Sun.parse(modelData.at, new Date())
                    width: parent.width; height: 54
                    Cover { width: 86; height: 54; radius: 9; item: { Config.c; return Engine.cover(slot.modelData.source); } border { width: slot.index === card.current ? 2 : 0; color: Theme.text } }
                    Field { x: 92; y: 11; width: 120; bare: true; text: slot.modelData.name ?? ""; onDone: t => root.change(card.modelData.id, s => { s.slots[slot.index].name = t.trim(); }) }
                    Field { x: 220; y: 11; width: 120; hint: "07:30, sunset-30"; bad: slot.at < 0; text: slot.modelData.at; onDone: t => root.change(card.modelData.id, s => { s.slots[slot.index].at = t.trim().toLowerCase(); }) }
                    Label { x: 350; height: 54; text: slot.at < 0 ? "Not a time" : /^sun/.test(slot.modelData.at) ? "= " + Sun.clock(slot.at) : ""; color: slot.at < 0 ? Theme.red : Theme.textFaint; font.pixelSize: 12 }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 6
                        Chip { text: Engine.describe(slot.modelData.source); icon: "wallpaper"; onClicked: Nav.ask(src => root.change(card.modelData.id, s => { s.slots[slot.index].source = src; }), false) }
                        Chip { icon: "close"; enabled: card.modelData.slots.length > 1; onClicked: root.change(card.modelData.id, s => { s.slots.splice(slot.index, 1); }) }
                    }
                }
            }
            Chip { icon: "add"; text: "Add a time"; onClicked: root.change(card.modelData.id, s => { s.slots.push({ name: "New", at: "18:00", source: s.slots[0]?.source ?? null }); }) }
        }
    }
    Label { width: parent.width; wrapMode: Text.Wrap; text: "Times can be a clock time (07:30) or follow the sun: sunrise, sunset, sunset-45, sunrise+20 (minutes). Each time can use one wallpaper, a collection or a slideshow."; color: Theme.textFaint; font.pixelSize: 11 }
}
