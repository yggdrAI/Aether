import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

// How Dolphin looks and starts. Everything is one of Dolphin's own settings; ~/.local/bin/aether-files writes them.
Page {
    id: root
    property var c: ({})
    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/aether-files"
    property var queue: []
    function put(key: string, v: var): void { c = Object.assign({}, c, { [key]: v }); queue = [...queue.filter(q => q[1] !== key), ["set", key, String(v)]]; save.restart(); }
    function run(args: var): void { queue = [...queue, args]; save.restart(); }
    Component.onCompleted: read.running = true
    Timer { id: save; interval: 180; onTriggered: { if (work.running) { restart(); return; } if (!root.queue.length) { read.running = true; return; } const q = root.queue[0]; root.queue = root.queue.slice(1); work.command = [root.tool, ...q]; work.running = true; } }
    Process { id: work; onExited: save.restart() }
    Process { id: read; command: [root.tool, "get"]; stdout: StdioCollector { onStreamFinished: { try { if (!root.queue.length) root.c = JSON.parse(text); } catch (e) {} } } }
    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Hint: Label { width: parent?.width ?? 0; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11 }
    component Half: Range { width: (parent.width - 20) / 2 }
    component Flip: Line { id: flip; property string key; Toggle { on: root.c[flip.key] ?? false; onToggled: root.put(flip.key, !on) } }

    Card {
        Head { text: "Profiles" }
        Flow {
            width: parent.width; spacing: 6
            Repeater { model: root.c.profiles ?? []; Row { required property string modelData; spacing: 2; Chip { icon: "folder"; text: parent.modelData; onClicked: root.run(["profile", "use", parent.modelData]) } Chip { icon: "close"; text: ""; onClicked: root.run(["profile", "delete", parent.modelData]) } } }
            Field { width: 210; icon: "add"; hint: "Save the present look as"; onDone: t => { if (t.trim()) root.run(["profile", "save", t.trim()]); } }
        }
        Hint { text: "Changes on this page count for the next Dolphin window. Glass, tint and corners of open windows change at once: Glass, Files (Dolphin)." }
    }
    Card {
        Head { text: "View" }
        Choice { width: parent.width; options: [["0", "Icons"], ["2", "Compact"], ["1", "Details"]]; value: String(root.c.view ?? 0); onPicked: v => root.put("view", Number(v)) }
        Flow {
            width: parent.width; spacing: 20
            Half { label: "Icons"; from: 32; to: 128; step: 16; value: root.c.icons ?? 64; text: Math.round(value) + " px"; onMoved: v => root.put("icons", v) }
            Half { label: "Previews"; from: 48; to: 256; step: 16; value: root.c.previews ?? 96; text: Math.round(value) + " px"; onMoved: v => root.put("previews", v) }
            Half { label: "Rows in details"; from: 16; to: 48; step: 8; value: root.c.rows ?? 24; text: Math.round(value) + " px"; onMoved: v => root.put("rows", v) }
            Half { label: "Rows in compact"; from: 16; to: 48; step: 8; value: root.c.compact ?? 24; text: Math.round(value) + " px"; onMoved: v => root.put("compact", v) }
            Half { label: "Sidebar icons"; from: 16; to: 32; step: 2; value: root.c.sidebar ?? 22; text: Math.round(value) + " px"; onMoved: v => root.put("sidebar", v) }
            Half { label: "Text"; from: 8; to: 16; step: 1; value: root.c.font || 10; text: Math.round(value) + " pt"; onMoved: v => root.put("font", v) }
        }
        Flip { key: "show_previews"; title: "Previews"; note: "Pictures of what is in a file. Only for what is on screen, and kept for the next time" }
        Flip { key: "tight"; title: "Closer together"; note: "Less space between icons" }
        Flip { key: "hidden"; title: "Show hidden files" }
        Flip { key: "per_folder"; title: "One view for all folders"; note: "Off: every folder remembers its own view" }
    }
    Card {
        Head { text: "Behaviour" }
        Flip { key: "single"; title: "Open with a single click" }
        Flip { key: "session"; title: "Open where you left off"; note: "The tabs and folders of the last window" }
        Flip { key: "split"; title: "Start with two panes" }
        Flip { key: "tabs"; title: "Always show the tab bar" }
        Flip { key: "path"; title: "Full path in the address bar"; note: "Off: it starts at the nearest place in the sidebar" }
        Flip { key: "tips"; title: "Details when resting on a file" }
        Line { title: "Start folder"; note: "When it does not open where you left off"; Field { width: 230; icon: "home"; hint: String(root.c.start ?? ""); onDone: t => { if (t.trim().startsWith("/")) root.put("start", t.trim()); } } }
    }
    Card {
        Head { text: "Right-click menu" }
        Flip { key: "menu_tab"; title: "Open in new tab" }
        Flip { key: "menu_window"; title: "Open in new window" }
        Flip { key: "menu_split"; title: "Open in split view" }
        Flip { key: "menu_copy"; title: "Copy to and move to" }
        Flip { key: "menu_duplicate"; title: "Duplicate here" }
        Flip { key: "menu_location"; title: "Copy location" }
        Flip { key: "menu_terminal"; title: "Open terminal here" }
        Flip { key: "menu_sort"; title: "Sort by" }
        Flip { key: "menu_view"; title: "View mode" }
    }
}
