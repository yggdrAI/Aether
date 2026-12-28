import QtQuick
import Quickshell
import qs.components
import qs.services

Column {
    id: root
    spacing: 6
    Component.onCompleted: { Displays.refresh(); Brightness.refresh(); }
    Rectangle { // a new mode has to be confirmed
        visible: Displays.trial !== null; width: parent.width; height: 84; radius: Theme.radius; color: Theme.surfaceHover; border { width: 1; color: Theme.accent }
        Label { x: 14; y: 12; text: "Keep this picture?"; font { pixelSize: 13; weight: Font.DemiBold } }
        Label { x: 14; y: 44; height: 28; text: `Goes back in ${Displays.trial?.left ?? 0} s`; font.pixelSize: 12; color: Theme.textMuted }
        Row { anchors { right: parent.right; rightMargin: 12 } y: 44; spacing: 6; PillButton { text: "Go back"; onClicked: Displays.back() } PillButton { primary: true; text: "Keep"; onClicked: Displays.keepIt() } }
    }
    Column {
        width: parent.width; spacing: 6; visible: Brightness.available
        Heading { text: "Brightness" }
        Slider { width: parent.width; icon: "brightness_6"; value: Brightness.value; onMoved: v => Brightness.set(v) }
    }
    Heading { text: "Night light" }
    Item {
        width: parent.width; height: 34
        Slider {
            width: parent.width - 54; icon: "nightlight"; dimmed: !NightLight.active; value: (6000 - Settings.nightTemperature) / 3500; words: Settings.nightTemperature + " K"
            onMoved: v => NightLight.warmth(6000 - v * 3500); onIconClicked: NightLight.toggle()
        }
        Switch { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } on: NightLight.active; onToggled: NightLight.toggle() }
    }
    Repeater {
        model: ScriptModel { values: Displays.list; objectProp: "name" }
        Column {
            id: screen
            required property var modelData
            readonly property var m: Displays.named(modelData.name) ?? modelData
            readonly property var rates: m.sizes.find(s => s.size === m.size)?.rates ?? []
            property bool all: false
            width: root.width; spacing: 6
            Heading { text: screen.m.model + (screen.m.model === screen.m.name ? "" : "  ·  " + screen.m.name) }
            Segments { visible: screen.rates.length > 1 && screen.rates.length < 6; width: parent.width; options: screen.rates.map(r => [r, r + " Hz"]); value: screen.m.rate; onChosen: v => Displays.use(screen.m.name, screen.m.size, v) }
            Line { visible: screen.rates.length < 2; still: true; icon: "speed"; title: "Refresh rate"; word: screen.m.rate + " Hz" }
            Line { icon: "aspect_ratio"; title: "Resolution"; word: screen.m.size.replace("x", " × "); onClicked: screen.all = !screen.all }
            Repeater {
                model: screen.all ? screen.m.sizes : []
                Line { required property var modelData; icon: on ? "check" : "monitor"; on: modelData.size === screen.m.size; title: modelData.size.replace("x", " × "); word: "up to " + modelData.rates[0] + " Hz"; onClicked: Displays.fit(screen.m.name, modelData.size) }
            }
        }
    }
}
