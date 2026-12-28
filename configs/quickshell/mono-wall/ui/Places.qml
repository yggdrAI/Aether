import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.components
import qs.engine

// Workspaces and Monitors pages: one tile per place, click to change what it shows
Page {
    id: root
    property bool monitors: false
    readonly property var spaces: [...Array(10).keys()].map(i => String(i + 1)).concat(Hyprland.workspaces.values.filter(w => w.id < 0 && !w.name.startsWith("special") || w.id > 10).map(w => Engine.wsKey(w)))
    readonly property var displays: [...new Set([...Quickshell.screens.map(s => s.name), ...Object.keys(Config.state.monitors), ...Object.keys(Config.c.assign).map(k => k.split(":")[0]).filter(m => m !== "*")])]
    readonly property var screens: Quickshell.screens.map(s => s.name)
    Card {
        Line {
            title: root.monitors ? "Different wallpaper on each display" : "Different wallpaper on each workspace"
            note: root.monitors ? "Off: every display shows the same" : "Off: every workspace shows the same. Your choices are kept for when you turn it back on."
            Toggle { readonly property string k: root.monitors ? "perMonitor" : "perWorkspace"; on: Config.c[k]; onToggled: Config.edit(c => { c[k] = !c[k]; }) }
        }
    }
    Grid {
        id: grid
        columns: Math.max(2, Math.floor(root.width / 230)); spacing: 12; width: parent.width
        Repeater {
            model: root.monitors ? ["*", ...root.displays] : ["*", ...root.spaces]
            Rectangle {
                id: tile
                required property string modelData
                readonly property bool base: modelData === "*"
                readonly property string key: root.monitors ? `${modelData}:*` : `*:${modelData}`
                readonly property var own: Config.c.assign[key] ?? null
                readonly property var src: own ?? Config.c.assign["*:*"] ?? null
                readonly property bool current: !base && (root.monitors ? modelData === Engine.monitor : modelData === Engine.workspace)
                width: (parent.width - (grid.columns - 1) * 12) / grid.columns; height: width * 0.56 + 74; radius: 16
                color: mouse.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: current ? 2 : 1; color: current ? Theme.text : Theme.border }
                opacity: base || (root.monitors ? Config.c.perMonitor && root.screens.includes(modelData) : Config.c.perWorkspace) ? 1 : 0.5
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.ask(s => Engine.assign([tile.key], s), true) }
                Cover { id: pic; x: 7; y: 7; width: parent.width - 14; height: width * 0.56; radius: 11; item: { Config.c; Engine.showing; Library.items; return Engine.cover(tile.src); } play: mouse.containsMouse; opacity: tile.own || tile.base ? 1 : 0.45 }
                Label { x: 14; anchors { top: pic.bottom; topMargin: 6 } height: 20; text: tile.base ? "Default" : root.monitors ? tile.modelData : isNaN(tile.modelData) ? tile.modelData : "Workspace " + tile.modelData; font.weight: Font.DemiBold }
                Label { x: 14; anchors { top: pic.bottom; topMargin: 25 } height: 16; width: parent.width - 28; text: tile.own || tile.base ? ({ wallpaper: "", collection: "Collection: ", slideshow: "Slideshow: ", schedule: "Schedule: " }[tile.src?.type] ?? "") + Engine.describe(tile.src) : "Same as default"; color: Theme.textMuted; font.pixelSize: 11 }
                Chip { anchors { right: parent.right; top: pic.bottom; rightMargin: 8; topMargin: 8 } visible: tile.own !== null && !tile.base; icon: "close"; onClicked: Engine.assign([tile.key], null) }
                Label { x: 14; anchors { bottom: parent.bottom; bottomMargin: 6 } height: 14; font.pixelSize: 10; color: Theme.textFaint; text: root.monitors && !tile.base ? (root.screens.includes(tile.modelData) ? "Connected" : "Not connected") : tile.current ? "You are here" : "" }
            }
        }
    }
    Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11; text: root.monitors ? "A display's wallpaper covers all its workspaces. To change one workspace on one display, choose both in the Apply bar of the gallery." : "Click a workspace to give it a wallpaper, collection, slideshow or schedule." }
    Card {
        visible: !root.monitors
        Label { text: "Transition per workspace"; font.weight: Font.DemiBold }
        Repeater {
            model: root.monitors ? [] : root.spaces
            Line {
                id: tr
                required property string modelData
                title: modelData
                Choice { width: Math.min(root.width - 110, 640); layoutDirection: Qt.LeftToRight; options: [["", "Default"], ["fade", "Fade"], ["crossfade", "Cross"], ["wipe", "Wipe"], ["wave", "Wave"], ["grow", "Grow"], ["center", "Center"], ["slide", "Slide"], ["random", "Random"]]; value: Config.c.transition.perWorkspace[tr.modelData] ?? ""; onPicked: v => Config.edit(c => { if (v) c.transition.perWorkspace[tr.modelData] = v; else delete c.transition.perWorkspace[tr.modelData]; }) }
            }
        }
    }
}
