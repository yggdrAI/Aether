import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

// The Dynamic Island at the top centre. Its settings belong to the shell (~/.config/aether-shell/settings.json), so they are
// read from there, and changed by asking the shell: writing the file from here would drop what this page does not know.
Page {
    id: root
    property var c: ({})
    FileView { path: Quickshell.env("HOME") + "/.config/aether-shell/settings.json"; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: try { root.c = JSON.parse(text()); } catch (e) {} }
    readonly property bool on: c.island ?? true
    function at(key: string, normal: var): var { return c[key] ?? normal; }
    function put(key: string, v: var): void { const k = key.replace(/^island(?=.)/, ""); root.c = Object.assign({}, root.c, { [key]: v }); ask([ "set", k.charAt(0).toLowerCase() + k.slice(1), String(v)]); }
    function ask(args: var): void { Quickshell.execDetached(["qs", "-c", "aether", "ipc", "call", "island", ...args]); }
    property var next: ({}) // sliders: only the last value of a moment is sent
    function slide(key: string, v: real): void { root.c = Object.assign({}, root.c, { [key]: v }); next = Object.assign({}, next, { [key]: v }); send.restart(); }
    Timer { id: send; interval: 120; onTriggered: { const n = root.next; root.next = {}; for (const k in n) root.put(k, n[k]); } }

    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Flag: Line { property string key; property bool normal: true; Toggle { on: root.at(parent.parent.key, parent.parent.normal); onToggled: root.put(parent.parent.key, !on) } }

    Card {
        Flag { title: "Dynamic Island"; note: root.on ? "A small capsule at the top centre that grows when there is something to tell" : "Volume and notifications are shown the usual way instead"; key: "island" }
    }
    Card {
        opacity: root.on ? 1 : 0.45; enabled: root.on
        Head { text: "What it shows" }
        Flag { title: "Music"; note: "Cover and title when something starts, and the player on a click"; key: "islandMedia" }
        Flag { title: "System events"; note: "Bluetooth, headphones, sound output, network, battery and downloads. An almost empty battery is always told."; key: "islandEvents" }
        Flag { title: "Notifications"; note: "Off: they appear as cards in the corner"; key: "islandNotes" }
        Flag { title: "Text of notifications"; note: "Off: only which app it is, until you click. Codes and passwords are hidden either way, and everything while the screen is recorded."; key: "islandPreview" }
        Flag { title: "Quiet over full screen programs"; note: "Only urgent news and the volume are shown over a game or a film"; key: "islandQuiet" }
    }
    Card {
        opacity: root.on ? 1 : 0.45; enabled: root.on
        Head { text: "Time and place" }
        Flow {
            width: parent.width; spacing: 20
            Range { width: (parent.width - 20) / 2; label: "News stays for"; from: 2; to: 10; step: 0.5; value: root.at("islandSeconds", 4); text: value + " s"; onMoved: v => root.slide("islandSeconds", v) }
            Range { width: (parent.width - 20) / 2; label: "Notifications stay for"; from: 2; to: 20; step: 1; value: root.at("toastSeconds", 6); text: value + " s"; onMoved: v => root.slide("toastSeconds", v) }
            Range { width: (parent.width - 20) / 2; label: "Further down"; from: 0; to: 24; step: 1; value: root.at("islandOffset", 0); text: value > 0 ? value + " px" : "In line with the status bar"; onMoved: v => root.slide("islandOffset", v) }
        }
        Line { title: "Displays"; note: "News always appears on the display in use"; Choice { options: [["all", "Every display"], ["active", "The one in use"]]; value: root.at("islandDisplays", "all"); onPicked: v => root.put("islandDisplays", v) } }
    }
    Card {
        opacity: root.on ? 1 : 0.45; enabled: root.on
        Head { text: "Motion" }
        Flag { title: "Reduced motion"; note: "It changes size at once and only fades. Also on when reduced motion is chosen for the whole desktop."; key: "islandStill"; normal: false }
        Range { width: parent.width; opacity: root.at("islandStill", false) ? 0.45 : 1; label: "Liveliness"; from: 0; to: 1.5; step: 0.05; value: root.at("islandMotion", 1); text: Math.round(value * 100) + "%"; onMoved: v => root.slide("islandMotion", v) }
    }
    Row {
        spacing: 8; enabled: root.on; opacity: root.on ? 1 : 0.45
        Chip { icon: "play_arrow"; text: "Show it"; onClicked: root.ask(["tell", "battery"]) }
        Chip { icon: "restart_alt"; text: "Everything back to normal"; onClicked: { const n = { islandMedia: true, islandEvents: true, islandNotes: true, islandPreview: true, islandQuiet: true, islandSeconds: 4, toastSeconds: 6, islandOffset: 0, islandDisplays: "all", islandStill: false, islandMotion: 1 }; for (const k in n) if (root.at(k, n[k]) !== n[k]) root.put(k, n[k]); } }
    }
}
