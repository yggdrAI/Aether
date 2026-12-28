import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

// Every installed application
Item {
    id: root
    property string filter: "all"
    property string sort: "name"
    readonly property string view: Store.settings?.view ?? "grid"
    readonly property real month: Date.now() / 1000 - 30 * 86400
    readonly property var tests: ({ all: a => a.visible, user: a => a.visible && !a.system, system: a => a.system, Development: a => a.visible && a.category === "Development", Multimedia: a => a.visible && a.category === "Multimedia", Gaming: a => a.visible && a.category === "Gaming", Internet: a => a.visible && a.category === "Internet", Utilities: a => a.visible && ["Utilities", "Productivity"].includes(a.category),
        fresh: a => a.visible && a.installed > month, updated: a => a.visible && a.updated > month && a.updated > a.installed + 60, running: a => !!Store.running[a.id], hidden: a => a.hidden || a.disabled || !a.visible, repo: a => a.visible && ["cachyos", "arch", "other"].includes(a.source), aur: a => a.source === "aur", flatpak: a => a.source === "flatpak" || a.also.includes("flatpak"), appimage: a => a.source === "appimage", shortcut: a => a.source === "shortcut" || a.source === "user" })
    readonly property var shown: {
        const words = find.current.trim().toLowerCase().split(/\s+/).filter(w => w), test = tests[filter];
        const l = Store.apps.filter(a => test(a) && words.every(w => `${a.name} ${a.generic} ${a.desc} ${a.pkg} ${a.id}`.toLowerCase().includes(w)));
        const by = { name: (a, b) => a.name.localeCompare(b.name), size: (a, b) => b.size - a.size, installed: (a, b) => b.installed - a.installed, updated: (a, b) => b.updated - a.updated, used: (a, b) => b.used - a.used };
        return l.sort(by[sort]);
    }
    Shortcut { sequences: ["Ctrl+F"]; onActivated: find.input.forceActiveFocus() }
    Flow {
        id: chips
        width: parent.width - 330; spacing: 6
        Repeater { model: [["all", "All"], ["user", "Yours"], ["system", "System"], ["Development", "Development"], ["Multimedia", "Multimedia"], ["Gaming", "Gaming"], ["Internet", "Internet"], ["Utilities", "Utilities"], ["fresh", "New this month"], ["updated", "Updated this month"], ["running", "Running"], ["hidden", "Hidden"], ["repo", "Pacman"], ["aur", "AUR"], ["flatpak", "Flatpak"], ["appimage", "AppImage"], ["shortcut", "Shortcuts"]]
            Chip { required property var modelData; text: modelData[1]; on: root.filter === modelData[0]; onClicked: root.filter = modelData[0] } }
    }
    Column {
        anchors.right: parent.right; spacing: 6; width: 316
        Row {
            anchors.right: parent.right; spacing: 6
            Field { id: find; width: 206; height: 30; icon: "search"; hint: "Search applications"; Component.onCompleted: { if (Nav.search) { input.text = Nav.search; Nav.search = ""; } input.forceActiveFocus(); } }
            Repeater { model: [["grid", "grid_view"], ["list", "view_list"], ["compact", "density_small"]]; Chip { required property var modelData; implicitHeight: 30; implicitWidth: 30; icon: modelData[1]; on: root.view === modelData[0]; onClicked: Store.set("view", modelData[0]) } }
        }
        Row { anchors.right: parent.right; spacing: 6; Repeater { model: [["name", "Name"], ["size", "Size"], ["installed", "Newest"], ["updated", "Updated"], ["used", "Used"]]; Chip { required property var modelData; text: modelData[1]; on: root.sort === modelData[0]; onClicked: root.sort = modelData[0] } } }
    }
    Label { id: count; y: Math.max(chips.height, 64) + 10; text: `${root.shown.length} application${root.shown.length === 1 ? "" : "s"}`; color: Theme.textFaint; font.pixelSize: 12 }
    Empty { anchors.centerIn: parent; visible: !root.shown.length; busy: !Store.loaded; icon: Store.loaded ? "search_off" : "progress_activity"; text: Store.loaded ? "No application matches" : "Reading what is installed" }
    GridView {
        id: grid
        anchors { fill: parent; topMargin: count.y + 26 } visible: root.view === "grid"; clip: true; boundsBehavior: Flickable.StopAtBounds
        readonly property int across: Math.max(2, Math.floor(width / 232))
        cellWidth: Math.floor((width - 8) / across); cellHeight: 122
        model: ScriptModel { values: grid.visible ? root.shown : []; objectProp: "id" }
        delegate: Item {
            id: cell
            required property var modelData
            width: grid.cellWidth; height: 122
            Rectangle {
                anchors { fill: parent; rightMargin: 10; bottomMargin: 10 } radius: 16; color: tap.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border }
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                AppIcon { x: 14; y: 14; implicitSize: 42; icon: cell.modelData.icon; scale: tap.containsMouse ? 1.06 : 1; Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.give } } }
                Rectangle { x: 50; y: 50; width: 9; height: 9; radius: 5; visible: !!Store.running[cell.modelData.id]; color: Theme.accent; border { width: 1; color: Theme.inverse } }
                Column { x: 68; y: 14; width: parent.width - 80; spacing: 2
                    Label { width: parent.width; text: cell.modelData.name; textFormat: Text.PlainText; font.weight: Font.DemiBold }
                    Label { width: parent.width; height: 30; text: cell.modelData.desc; textFormat: Text.PlainText; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2; verticalAlignment: Text.AlignTop } }
                Row { x: 14; y: 80; spacing: 6; Source { origin: cell.modelData.source } Tag { visible: cell.modelData.also.length > 0; text: "+ " + cell.modelData.also.map(s => Api.sources[s]).join(", ") } }
                Label { anchors { right: parent.right; rightMargin: 14 } y: 80; height: 20; visible: cell.modelData.size > 0; text: Api.size(cell.modelData.size); color: Theme.textFaint; font.pixelSize: 11 }
                MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.open(cell.modelData.id, "") }
            }
        }
    }
    Scroll { view: grid }
    ListView {
        id: list
        anchors { fill: parent; topMargin: count.y + 26; rightMargin: 8 } visible: root.view !== "grid"; clip: true; boundsBehavior: Flickable.StopAtBounds; spacing: root.view === "list" ? 4 : 0
        readonly property bool compact: root.view === "compact"
        model: ScriptModel { values: list.visible ? root.shown : []; objectProp: "id" }
        delegate: Row2 {
            id: line
            required property var modelData
            width: list.width; height: list.compact ? 34 : 54; icon: modelData.icon || "application-x-executable"; title: modelData.name; note: list.compact ? "" : modelData.desc
            onClicked: Nav.open(modelData.id, "")
            Label { height: 28; width: 150; visible: list.width > 700; text: line.modelData.version; color: Theme.textFaint; font.pixelSize: 11 }
            Label { height: 28; width: 100; visible: list.width > 820; text: Api.when(line.modelData.updated); color: Theme.textFaint; font.pixelSize: 11 }
            Label { height: 28; width: 64; horizontalAlignment: Text.AlignRight; text: line.modelData.size ? Api.size(line.modelData.size) : ""; color: Theme.textMuted; font.pixelSize: 11 }
            Item { width: 76; height: 28; Source { anchors { right: parent.right; verticalCenter: parent.verticalCenter } origin: line.modelData.source } }
        }
    }
    Scroll { view: list }
}
