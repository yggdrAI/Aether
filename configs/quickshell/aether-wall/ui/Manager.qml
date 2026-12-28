import QtQuick
import QtQuick.Dialogs
import Quickshell
import qs.components
import qs.engine

FloatingWindow {
    id: root
    title: "Wallpapers"
    implicitWidth: 1280; implicitHeight: 800; minimumSize: Qt.size(980, 600)
    color: "transparent"
    onClosed: Nav.open = false
    readonly property string page: Nav.page
    readonly property bool gallery: ["all", "live", "video", "favourites", "recent"].includes(page)
    readonly property bool panel: gallery || (page === "collections" && Nav.collection !== "")
    readonly property var paths: {
        if (!gallery) return [];
        const q = Nav.search.trim().toLowerCase().split(/\s+/).filter(w => w);
        let list = page === "favourites" ? Config.c.favourites.map(p => Library.byPath[p]) : page === "recent" ? Config.state.recent.map(p => Library.byPath[p]) : Library.items;
        list = list.filter(i => i && i.kind !== "broken" && (page !== "live" || i.kind === "shader" || i.fmt === "GIF") && (page !== "video" || i.kind === "video" && i.fmt !== "GIF"));
        if (Nav.category) list = list.filter(i => i.category === Nav.category);
        if (q.length) list = list.filter(i => { const t = `${i.name} ${i.category} ${i.fmt} ${Engine.kinds[i.kind]} ${i.w}x${i.h}`.toLowerCase(); return q.every(w => t.includes(w)); });
        if (page !== "recent") list = [...list].sort((a, b) => sort.value === "new" ? b.mtime - a.mtime : sort.value === "size" ? b.w * b.h - a.w * a.h : a.name.localeCompare(b.name) || (a.path < b.path ? -1 : 1));
        return list.map(i => i.path);
    }

    Rectangle {
        id: body
        anchors.fill: parent; color: Theme.glass; focus: true
        opacity: 0; Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: Theme.slow } }
        Keys.onEscapePressed: Nav.open = false
        Shortcut { sequences: ["Ctrl+F", "/"]; enabled: root.gallery && !find.input.activeFocus; onActivated: find.input.forceActiveFocus() }

        Shortcut { sequence: "Ctrl+O"; enabled: root.gallery; onActivated: chooser.open() }

        // Sections
        Column {
            x: 14; y: 20; width: 186; spacing: 2
            Label { x: 10; height: 38; text: "Wallpapers"; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }
            Item { width: 1; height: 6 }
            Repeater {
                model: Nav.sections
                Rectangle {
                    id: entry
                    required property var modelData
                    readonly property bool on: modelData !== null && modelData[0] === Nav.page
                    width: 186; height: modelData ? 34 : 13; radius: 10
                    color: on ? Theme.surfaceActive : tap.containsMouse && modelData ? Theme.surfaceHover : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Rectangle { visible: !entry.modelData; x: 10; y: 6; width: 166; height: 1; color: Theme.border }
                    Icon { x: 10; height: 34; visible: !!entry.modelData; name: entry.modelData?.[1] ?? ""; size: 18; fill: entry.on ? 1 : 0; color: entry.on ? Theme.text : Theme.textMuted }
                    Label { x: 38; height: 34; visible: !!entry.modelData; text: entry.modelData?.[2] ?? ""; color: entry.on ? Theme.text : Theme.textMuted }
                    MouseArea { id: tap; anchors.fill: parent; enabled: !!entry.modelData; hoverEnabled: true; onClicked: Nav.go(entry.modelData[0]) }
                }
            }
        }
        // Quick controls
        Flow {
            anchors { left: parent.left; leftMargin: 22; bottom: parent.bottom; bottomMargin: 20 } width: 176; spacing: 6
            Chip { icon: "animation"; text: "Live"; on: Config.c.live; onClicked: Engine.toggleLive() }
            Chip { icon: "slideshow"; text: "Shows"; on: !Config.c.slideshow.paused; onClicked: Engine.toggleShows() }
            Chip { icon: Engine.paused ? "play_arrow" : "pause"; onClicked: Engine.paused = !Engine.paused }
            Chip { icon: "skip_previous"; onClicked: Engine.move(-1, false) }
            Chip { icon: "skip_next"; onClicked: Engine.move(1, false) }
            Chip { icon: "shuffle"; onClicked: Engine.move(1, true) }
        }
        Rectangle { x: 212; width: 1; height: parent.height; color: Theme.border }

        Item {
            id: main
            x: 232; y: 20; width: parent.width - x - (root.panel ? 340 : 20); height: parent.height - 20 - (apply.visible ? 66 : 16)
            Label { height: 34; text: Nav.sections.find(s => s && s[0] === Nav.page)[2]; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }
            Row {
                anchors.right: parent.right; spacing: 6; visible: root.gallery
                Field { id: find; width: 190; height: 30; icon: "search"; hint: "Search"; text: ""; input.onTextChanged: Nav.search = current; Component.onCompleted: input.text = Nav.search }
                Chip { height: 30; icon: "add"; text: "Import"; onClicked: chooser.open() }
            }
            Item {
                y: 44; width: parent.width; height: parent.height - 44
                Item {
                    anchors.fill: parent; visible: root.gallery
                    Flow {
                        id: filters
                        width: parent.width - sort.width - 14; spacing: 6
                        Chip { text: "All"; on: !Nav.category; onClicked: Nav.category = "" }
                        Repeater { model: Library.categories; Chip { required property string modelData; text: modelData; on: Nav.category === modelData; onClicked: Nav.category = on ? "" : modelData } }
                    }
                    Choice { id: sort; anchors.right: parent.right; visible: root.page !== "recent"; value: "name"; options: [["name", "Name"], ["new", "Newest"], ["size", "Largest"]]; onPicked: v => value = v }
                    Gallery { anchors { fill: parent; topMargin: filters.height + 12 } paths: root.paths; empty: Nav.search || Nav.category ? "Nothing matches" : root.page === "favourites" ? "Press the heart on a wallpaper to keep it here" : root.page === "video" ? "Drop MP4 or WebM files here, or press Import" : "Drop pictures and videos here, or press Import" }
                }
                Loader {
                    anchors.fill: parent; active: !root.gallery
                    sourceComponent: ({ collections: cCollections, slideshows: cSlideshows, schedules: cSchedules, workspaces: cWorkspaces, monitors: cMonitors, settings: cSettings, windows: cWindows, files: cFiles, glass: cGlass, motion: cMotion, island: cIsland, lock: cLock })[root.page] ?? null
                }
            }
        }
        Component { id: cCollections; Collections {} }
        Component { id: cSlideshows; Slideshows {} }
        Component { id: cSchedules; Schedules {} }
        Component { id: cWorkspaces; Places {} }
        Component { id: cMonitors; Places { monitors: true } }
        Component { id: cSettings; SettingsPage {} }
        Component { id: cWindows; WindowsPage {} }
        Component { id: cFiles; FilesPage {} }
        Component { id: cGlass; GlassPage {} }
        Component { id: cMotion; MotionPage {} }
        Component { id: cIsland; IslandPage {} }
        Component { id: cLock; LockPage {} }

        Loader { anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 20; bottomMargin: 66 } width: 300; active: root.panel; sourceComponent: Inspector {} }

        // Where Apply goes
        Item {
            id: apply
            visible: root.panel || ["slideshows", "schedules"].includes(root.page)
            anchors { left: main.left; right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 16 } height: 34
            Row {
                spacing: 5; anchors.verticalCenter: parent.verticalCenter
                Label { height: 28; text: "Apply to"; color: Theme.textMuted; font.pixelSize: 12; rightPadding: 4 }
                Chip { text: "Every workspace"; on: !Nav.spaces.length; onClicked: Nav.spaces = [] }
                Repeater {
                    model: 10
                    Chip { required property int index; readonly property string ws: String(index + 1); text: ws; implicitWidth: 28; on: Nav.spaces.includes(ws); onClicked: Nav.spaces = on ? Nav.spaces.filter(s => s !== ws) : [...Nav.spaces, ws].sort((a, b) => a - b) }
                }
                Item { width: 8; height: 1; visible: displays.visible }
                Choice { id: displays; visible: Quickshell.screens.length > 1; options: [["*", "Every display"], ...Quickshell.screens.map(s => [s.name, s.name])]; value: Nav.display; onPicked: v => Nav.display = v }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
                Label { height: 28; text: Library.message || (Library.converting ? "Converting a video…" : ""); color: Theme.textMuted; font.pixelSize: 12 }
                Chip { visible: Nav.undo !== null; icon: "undo"; text: "Undo"; onClicked: Nav.revert() }
            }
        }

        DropArea {
            id: drop
            anchors.fill: parent; keys: ["text/uri-list"]
            onDropped: e => { if (e.hasUrls) { e.accept(Qt.CopyAction); Library.importFiles(e.urls, Nav.category); } }
            Rectangle {
                anchors { fill: parent; margins: 12 } radius: 16; visible: drop.containsDrag; color: Qt.alpha(Theme.glass, 0.86); border { width: 2; color: Theme.text }
                Column { anchors.centerIn: parent; spacing: 10; Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "download"; size: 42 } Label { text: "Drop to add to your wallpapers"; font.pixelSize: 16 } }
            }
        }
        SourcePicker { anchors.fill: parent }
        FileDialog {
            id: chooser
            title: "Choose wallpapers"; fileMode: FileDialog.OpenFiles; currentFolder: Library.url(Config.home + "/Pictures")
            nameFilters: ["Wallpapers (*.jpg *.jpeg *.png *.webp *.mp4 *.webm *.mkv *.mov *.gif *.frag)", "All files (*)"]
            onAccepted: Library.importFiles(selectedFiles, Nav.category)
        }
    }
}
