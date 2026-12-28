import QtQuick
import qs.components

// How the desktop moves: ~/.config/mono-shell/motion.json, kept by Theme.qml. Hyprland and all Obsidian
// programs follow at once.
Page {
    id: root
    readonly property var names: ({
        scale: "Scale in", rise: "Rise", fade: "Fade", none: "Off", dock: "To the dock", depth: "Slide with depth", slide: "Slide", vertical: "Vertical",
        magnify: "Magnify", simple: "Without magnifying", grow: "Grow", never: "Never", battery: "On battery", always: "Always"
    })
    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Hint: Label { width: parent?.width ?? 0; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11 }
    component Dial: Range {
        property string key
        width: (parent.width - 20) / 2
        from: Theme.dials[key][0]; to: Theme.dials[key][1]; step: 0.05
        value: Theme.dial(key); text: Math.round(value * 100) + "%"
        onMoved: v => { Theme.tune(key, v); demo.play(); }
    }
    component Kind: Line {
        property string key
        property var words: ({})
        Choice { options: Theme.styles[parent.parent.key].map(s => [s, parent.parent.words[s] ?? root.names[s]]); value: Theme.dial(parent.parent.key); onPicked: v => { Theme.tune(parent.parent.key, v); demo.play(); } }
    }

    Card {
        Line { title: "Animations"; note: Theme.motionOn ? "Windows, workspaces, dock, launcher, panels, notifications and menus" : "Everything appears at once"; Toggle { on: Theme.motionOn; onToggled: Theme.tune("on", !on) } }
        Line { title: "Reduced motion"; note: "Nothing travels or changes size: things only fade, briefly. Your choices below are kept."; Toggle { on: Theme.reduced; onToggled: Theme.tune("reduced", !on) } }
    }
    Card {
        opacity: Theme.motionOn ? 1 : 0.45; enabled: Theme.motionOn
        Head { text: "Style" }
        Choice { width: parent.width; options: [["cinematic", "Obsidian Cinematic"], ["fluid", "Fluid"], ["minimal", "Minimal"], ["performance", "Performance"], ["custom", "Custom"]]; value: Theme.look; onPicked: v => { if (v !== "custom") { Theme.pick(v); demo.play(); } } }
        Hint { text: ({ cinematic: "Layered and calm: depth between workspaces, windows go to the dock, parts arrive one after another.", fluid: "Lighter and softer, with full slides and a little give at the end.", minimal: "Short fades and small movements.", performance: "Quick and cheap to draw: smaller shadows, thinner blur, no picture of windows on the way to the dock.", custom: "Your own mix. Change anything below." })[Theme.look] ?? "" }
        Demo { id: demo; width: parent.width }
        Flow {
            width: parent.width; spacing: 20
            Dial { label: "Speed"; key: "speed" }
            Dial { label: "Intensity: how far things move"; key: "intensity" }
            Dial { label: "Spring: how much they give at the end"; key: "spring" }
            Dial { label: "Shadow under windows"; key: "shadow" }
            Range { width: (parent.width - 20) / 2; label: "Blur of the glass"; from: 0; to: 14; step: 1; value: Theme.blur; text: value > 0 ? Math.round(value) : "Off"; onMoved: v => Theme.set("", "blur", v) }
        }
    }
    Card {
        opacity: Theme.motionOn ? 1 : 0.45; enabled: Theme.motionOn
        Head { text: "Windows and workspaces" }
        Kind { title: "Windows"; key: "windows" }
        Kind { title: "Minimising"; key: "minimise" }
        Kind { title: "Workspaces"; key: "workspaces" }
        Line { title: "Wallpaper moves along"; note: "A little, as if it were further back. Rests on battery."; Toggle { on: Theme.dial("parallax"); onToggled: Theme.tune("parallax", !on) } }
    }
    Card {
        opacity: Theme.motionOn ? 1 : 0.45; enabled: Theme.motionOn
        Head { text: "Desktop" }
        Kind { title: "Dock"; key: "dock" }
        Kind { title: "Launcher"; key: "launcher" }
        Kind { title: "Notifications and Control Center"; key: "panels" }
        Kind { title: "Notification pop-ups"; key: "notices" }
        Kind { title: "Menus"; key: "menus" }
        Line { title: "One after another"; note: "Parts of a panel arrive slightly apart. They can be used from the start."; Toggle { on: Theme.dial("stagger"); onToggled: Theme.tune("stagger", !on) } }
    }
    Card {
        Head { text: "Saving power" }
        Kind { title: "Lighter effects"; note: "Smaller shadows, and the wallpaper stays still. Always: thinner blur as well."; key: "eco" }
    }
    Chip { icon: "restart_alt"; text: "Everything back to normal"; onClicked: { Theme.tune("on", true); Theme.tune("reduced", false); Theme.pick("cinematic"); demo.play(); } }
}
