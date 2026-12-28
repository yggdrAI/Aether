import QtQuick
import Quickshell
import qs.components
import qs.engine

Page {
    id: root
    readonly property var c: Config.c
    function flip(group: string, key: string): void { Config.edit(c => { if (group) c[group][key] = !c[group][key]; else c[key] = !c[key]; }); }
    function put(group: string, key: string, v: var): void { Config.edit(c => { c[group][key] = v; }); }
    readonly property var kinds: [["fade", "Fade"], ["crossfade", "Crossfade"], ["wipe", "Wipe"], ["wave", "Wave"], ["grow", "Grow"], ["center", "Center out"], ["outer", "Close in"], ["slide", "Slide"], ["dissolve", "Dissolve"]]
    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Flip: Toggle { property string group; property string key; on: group ? root.c[group][key] : root.c[key]; onToggled: root.flip(group, key) }

    Card {
        Head { text: "Transitions" }
        Choice { width: parent.width; options: [...root.kinds, ["random", "Random"]]; value: root.c.transition.type; onPicked: v => { root.put("transition", "type", v); test.restart(); } }
        Label { visible: root.c.transition.type === "random"; text: "Random picks from"; color: Theme.textMuted; font.pixelSize: 12 }
        Flow { width: parent.width; spacing: 6; visible: root.c.transition.type === "random"; Repeater { model: root.kinds; Chip { required property var modelData; text: modelData[1]; on: root.c.transition.pool.includes(modelData[0]); onClicked: Config.edit(c => { const p = c.transition.pool, k = modelData[0]; c.transition.pool = p.includes(k) ? p.filter(x => x !== k) : [...p, k]; }) } } }
        Range { width: parent.width; label: "When switching workspace"; from: 0; to: 2000; step: 20; value: root.c.transition.workspaceMs; text: (value / 1000).toFixed(2) + " s"; onMoved: v => root.put("transition", "workspaceMs", v) }
        Range { width: parent.width; label: "When the wallpaper changes"; from: 0; to: 5000; step: 50; value: root.c.transition.changeMs; text: (value / 1000).toFixed(2) + " s"; onMoved: v => root.put("transition", "changeMs", v) }
        Timer { id: test; interval: 350 }
    }
    Card {
        Head { text: "Live wallpapers" }
        Line { title: "Play live wallpapers"; note: "Off: they show their first frame"; Flip { key: "live" } }
        Line { title: "Mute all sound"; Flip { key: "mute" } }
        Line { title: "Pause when"; Choice { options: [["never", "Never"], ["fullscreen", "Fullscreen or maximised"], ["windows", "Any window is open"]]; value: root.c.performance.pause; onPicked: v => root.put("performance", "pause", v) } }
        Line { title: "Pause on battery"; Flip { group: "performance"; key: "battery" } }
        Line { title: "Generative wallpapers: frames per second"; Choice { options: [[15, "15"], [24, "24"], [30, "30"], [60, "60"]]; value: root.c.performance.shaderFps; onPicked: v => root.put("performance", "shaderFps", v) } }
        Line { title: "Generative wallpapers: resolution"; note: "Lower is lighter and softer"; Choice { options: [[0.5, "Half"], [0.75, "¾"], [1, "Full"]]; value: root.c.performance.shaderScale; onPicked: v => root.put("performance", "shaderScale", v) } }
        Line { title: "Videos: highest resolution"; note: "Larger videos get a lighter cached copy once. The original is not changed."; Choice { options: [[720, "720p"], [1080, "1080p"], [1440, "1440p"], [2160, "4K"], [0, "No limit"]]; value: root.c.performance.maxHeight; onPicked: v => root.put("performance", "maxHeight", v) } }
        Line { title: "Videos: highest frame rate"; Choice { options: [[24, "24"], [30, "30"], [60, "60"], [0, "No limit"]]; value: root.c.performance.maxFps; onPicked: v => root.put("performance", "maxFps", v) } }
    }
    Card {
        Head { text: "Automation" }
        Line { title: "Run slideshows"; Toggle { on: !root.c.slideshow.paused; onToggled: Engine.toggleShows() } }
        Line { title: "New collections change every"; Choice { options: [[5, "5 min"], [15, "15"], [30, "30"], [60, "60"]]; value: root.c.slideshow.minutes; onPicked: v => root.put("slideshow", "minutes", v) } }
        Line { title: "New collections play"; Choice { options: [["shuffle", "Shuffled"], ["sequential", "In order"]]; value: root.c.slideshow.order; onPicked: v => root.put("slideshow", "order", v) } }
        Line { title: "Next picture on every workspace switch"; note: "For workspaces that use a slideshow or collection"; Flip { group: "automation"; key: "onWorkspace" } }
        Line { title: "Hold slideshows behind fullscreen apps and games"; Flip { group: "performance"; key: "holdShows" } }
        Line { title: "Random wallpaper at startup"; note: "Changes the workspace you log in to"; Flip { group: "automation"; key: "randomOnStart" } }
        Line { title: "New displays start with"; note: "Used the first time a display is connected"; Row { spacing: 6; Chip { icon: "wallpaper"; text: Engine.describe(root.c.automation.connect.source); onClicked: Nav.ask(s => Config.edit(c => { c.automation.connect = { enabled: true, source: s }; }), true) } Toggle { anchors.verticalCenter: parent.verticalCenter; on: root.c.automation.connect.enabled; onToggled: Config.edit(c => { c.automation.connect.enabled = !c.automation.connect.enabled; }) } } }
    }
    Card {
        Head { text: "Look" }
        Line { title: "Show everything in greyscale"; Flip { group: "look"; key: "grey" } }
        Range { width: parent.width; label: "Darken"; to: 0.8; value: root.c.look.dim; onMoved: v => root.put("look", "dim", v) }
    }
    Card {
        Head { text: "Colours" }
        Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11; text: "One look for the bar, dock, panels, window buttons, borders and this window. Dynamic takes its tint from the wallpaper; greyscale wallpapers stay neutral." }
        Line { title: "Desktop"; note: "More of this under Glass"; Choice { options: Theme.modes; value: Theme.mode; onPicked: v => Theme.setMode(v) } }
        Line { title: "Terminal"; note: "Cursor, links, selection and blue"; Flip { group: "theme"; key: "terminal" } }
    }
    Card {
        Head { text: "Sunrise and sunset" }
        Line { title: "Location"; note: root.c.location.lat === null ? `Guessed from your time zone: ${Sun.lat.toFixed(1)}, ${Sun.lon.toFixed(1)}. Never sent anywhere.` : "Never sent anywhere"
            Row { spacing: 6
                Field { width: 96; hint: "Latitude"; text: root.c.location.lat ?? ""; onDone: t => { const n = parseFloat(t); root.put("location", "lat", Math.abs(n) <= 90 ? n : null); } }
                Field { width: 96; hint: "Longitude"; text: root.c.location.lon ?? ""; onDone: t => { const n = parseFloat(t); root.put("location", "lon", Math.abs(n) <= 180 ? n : null); } }
            }
        }
    }
    Card {
        Head { text: "Library" }
        Line { title: "~/Pictures/Wallpapers"; note: `${Library.items.length} wallpapers. Folders inside it become categories.`; Row { spacing: 6; Chip { icon: "folder_open"; text: "Open"; onClicked: Quickshell.execDetached(["xdg-open", Config.root_]) } Chip { icon: "refresh"; text: Library.busy ? "Looking…" : "Look for new files"; onClicked: Library.scan() } } }
        Repeater { model: root.c.folders; Line { required property string modelData; title: modelData; Chip { icon: "close"; onClicked: { Config.edit(c => { c.folders = c.folders.filter(f => f !== modelData); }); rescan.restart(); } } } }
        Field { width: 320; icon: "create_new_folder"; hint: "Add another folder, e.g. ~/Videos/Loops"; onDone: t => { const p = t.trim().replace(/^~/, Config.home).replace(/\/$/, ""); if (p.startsWith("/")) { Config.edit(c => { if (!c.folders.includes(p)) c.folders.push(p); }); rescan.restart(); } } }
        Timer { id: rescan; interval: 600; onTriggered: Library.scan() }
        Line { title: "Decode neighbouring workspaces ahead"; note: "Instant switching for up to three stills, about 8 MB each"; Flip { group: "performance"; key: "preload" } }
    }
}
