import QtQuick
import Quickshell
import qs.components

// Everything about the desktop's glass: ~/.config/aether-shell/theme.json. This window is made of
// it too, so every change shows at once.
Page {
    id: root
    property string part: "dock"
    readonly property var mine: Theme.own[part] ?? ({})
    readonly property bool shelf: part === "bar" || part === "dock"
    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Hint: Label { width: parent?.width ?? 0; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11 }
    // One slider for a value of everything (part "") or of a single component
    component Knob: Range {
        property string part: ""
        property string key
        property bool flip: false // shown the other way round: more is clearer
        readonly property var span: Theme.knobs[key]
        readonly property real now: Theme.knob(part, key)
        width: (parent.width - 20) / 2
        from: span[0]; to: span[1]; step: span[1] > 3 ? 1 : 0.02
        value: flip ? to + from - now : now
        text: (span[1] > 3 ? Math.round(now) + " px" : Math.round((flip ? (to - now) / (to - from) : now) * 100) + "%") + (part && Theme.own[part]?.[key] !== undefined ? "  ·  own" : "")
        onMoved: v => Theme.set(part, key, flip ? to + from - v : v)
    }

    Card {
        Head { text: "Style" }
        Choice { width: parent.width; options: Theme.modes; value: Theme.mode; onPicked: v => Theme.setMode(v) }
        Hint { text: ({ dynamic: "Takes colour and brightness from the window or wallpaper behind each piece of glass.", dark: "Always dark, with a trace of the colour behind it.", light: "Always light and frosted, with a trace of the colour behind it.", aether: "No colour at all. Light or dark, whichever suits what is behind it.", custom: "Your own colour, the same everywhere." })[Theme.mode] }
        Column {
            width: parent.width; spacing: 10; visible: Theme.mode === "custom"
            Item {
                width: parent.width; height: 24
                Rectangle {
                    id: rainbow
                    anchors.fill: parent; radius: 12
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.hsla(0, 0.5, 0.6, 1) } GradientStop { position: 0.17; color: Qt.hsla(0.17, 0.5, 0.6, 1) } GradientStop { position: 0.33; color: Qt.hsla(0.33, 0.5, 0.6, 1) } GradientStop { position: 0.5; color: Qt.hsla(0.5, 0.5, 0.6, 1) } GradientStop { position: 0.67; color: Qt.hsla(0.67, 0.5, 0.6, 1) } GradientStop { position: 0.83; color: Qt.hsla(0.83, 0.5, 0.6, 1) } GradientStop { position: 1; color: Qt.hsla(0.999, 0.5, 0.6, 1) } }
                }
                Rectangle { x: (parent.width - 24) * Theme.hue; width: 24; height: 24; radius: 12; color: Qt.hsla(Theme.hue, 0.5, 0.6, 1); border { width: 3; color: "#ffffff" } }
                MouseArea { anchors.fill: parent; preventStealing: true; function go(x: real): void { Theme.set("", "hue", Math.max(0, Math.min(0.999, (x - 12) / (width - 24)))); } onPressed: e => go(e.x); onPositionChanged: e => go(e.x) }
            }
            Range { width: parent.width; label: "Strength of the colour"; to: 0.8; value: Theme.strength; onMoved: v => Theme.set("", "strength", v) }
            Line { title: "Light glass with dark text"; Toggle { on: Theme.bright; onToggled: Theme.set("", "bright", !Theme.bright) } }
        }
    }
    Card {
        Head { text: "Material" }
        Flow {
            width: parent.width; spacing: 20
            Knob { label: "Transparency"; key: "opacity"; flip: true }
            Knob { label: "Blur"; key: "blur"; text: Theme.blur > 0 ? Theme.blur : "Off" }
            Knob { label: "Tint from behind"; key: "tint" }
            Knob { label: "Border"; key: "border" }
            Knob { label: "Highlight"; key: "highlight" }
            Knob { label: "Shadow"; key: "shadow" }
            Knob { label: "Corners"; key: "radius" }
        }
        Hint { text: "Glass gets denser by itself where text on it could not be read. Hyprland has one blur for the whole desktop, so its strength cannot differ between components." }
        Chip { icon: "restart_alt"; text: "Everything back to normal"; onClicked: Theme.reset() }
    }
    Card {
        Head { text: "Single components" }
        Flow {
            width: parent.width; spacing: 6
            Repeater { model: Theme.parts; Chip { required property var modelData; text: modelData[1] + (Theme.own[modelData[0]] ? "  •" : ""); on: root.part === modelData[0]; onClicked: root.part = modelData[0] } }
        }
        Line { visible: root.shelf; title: "Background"; note: "Clear: only the icons, straight on what is behind them"; Choice { options: [["glass", "Glass"], ["clear", "Clear"]]; value: Theme.clear(root.part) ? "clear" : "glass"; onPicked: v => Theme.set(root.part, "style", v === "glass" ? v : undefined) } }
        Flow {
            width: parent.width; spacing: 20; visible: !Theme.clear(root.part)
            Knob { part: root.part; label: "Transparency"; key: "opacity"; flip: true }
            Knob { part: root.part; label: "Tint from behind"; key: "tint" }
            Knob { part: root.part; label: "Border"; key: "border"; visible: !root.part.startsWith("aether-") && root.part !== "aether-keys" }
            Knob { part: root.part; label: "Highlight"; key: "highlight"; visible: !root.part.startsWith("aether-") && root.part !== "aether-keys" && root.part !== "lock" }
            Knob { part: root.part; label: "Shadow"; key: "shadow"; visible: !root.part.startsWith("aether-") && !["aether-keys", "lock", "bar", "snap"].includes(root.part) }
            Knob { part: root.part; label: "Corners"; key: "radius"; visible: !root.part.startsWith("aether-") && root.part !== "aether-keys" }
            Knob { part: root.part; label: "Blur"; key: "blur"; text: now > 0 ? now : "Off"; visible: root.part === "lock" }
        }
        Chip { visible: Object.keys(root.mine).length > 0; icon: "link"; text: "Use the shared values again"; onClicked: Theme.release(root.part) }
    }
}
