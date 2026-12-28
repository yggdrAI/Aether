import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

// Find and install applications
Item {
    id: root
    property string category: ""
    property string from: "all"
    property var results: null
    property var featured: null
    property var d: null
    property int shot: 0
    property string chosen: ""
    readonly property bool home: !find.current.trim() && !category
    function search(): void {
        const q = find.current.trim(), c = category, f = from;
        if (home) { if (!featured) Api.call("discover.featured", null, r => featured = r, e => Nav.say(e, true)); return; }
        const same = () => q === find.current.trim() && c === category && f === from;
        if (f === "aur") Api.call("aur.search", { q }, r => { if (same()) results = r.map(p => ({ key: "aur:" + p.name, name: p.name, summary: p.desc, icon: "", rating: null, isInstalled: p.isInstalled, note: `${p.votes} votes`, sources: [{ source: "aur", origin: "aur", pkg: p.name, version: p.version }] })); }, e => { results = []; Nav.say(e, true); });
        else if (f === "packages") Api.call("package.search", { q }, r => { if (same()) results = r.map(p => ({ key: "pkg:" + p.name, name: p.name, summary: p.desc, icon: "", rating: null, isInstalled: p.isInstalled, sources: [{ source: "repo", origin: p.origin, pkg: p.name, version: p.version, size: p.size, download: p.download }] })); });
        else Api.call("discover", { q, category: c }, r => { if (same()) results = f === "all" ? r : r.filter(g => g.sources.some(s => s.source === f)); }, e => { results = []; Nav.say(e, true); });
    }
    onCategoryChanged: search()
    onFromChanged: search()
    function show(g: var): void {
        chosen = ""; shot = 0;
        if (g.key.startsWith("aur:")) return Nav.find("aur", g.name);
        if (g.key.startsWith("pkg:")) return Nav.find("packages", g.name);
        Api.act("discover.detail", { key: g.key }, r => { d = r; chosen = r.sources[0]?.key ?? ""; Nav.item = g.key; });
    }
    function get(s: var): void { s.source === "flatpak" ? Api.plan("flatpak.install", { id: s.pkg, remote: s.remote }) : s.source === "aur" ? Api.plan("aur.install", { pk: [s.pkg] }) : Api.plan("plan.install", { pk: [s.pkg] }); }
    Component.onCompleted: { if (Nav.search) { find.input.text = Nav.search; Nav.search = ""; } search(); find.input.forceActiveFocus(); }
    Connections { target: Api; function onChanged() { root.featured = null; root.search(); if (Nav.item && root.d) Api.call("discover.detail", { key: root.d.key }, r => root.d = r); } }
    Timer { id: typing; interval: root.from === "aur" ? 450 : 140; onTriggered: root.search() }

    component Tile: Rectangle {
        id: tile
        required property var modelData
        height: 84; radius: 16; color: tap.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        StoreIcon { x: 14; y: 20; icon: tile.modelData.icon }
        Column { x: 70; y: 12; width: parent.width - 82; spacing: 2
            Label { width: parent.width; text: tile.modelData.name; textFormat: Text.PlainText; font.weight: Font.DemiBold }
            Label { width: parent.width; text: tile.modelData.summary; textFormat: Text.PlainText; color: Theme.textFaint; font.pixelSize: 11 }
            Row { spacing: 6
                Repeater { model: [...new Set(tile.modelData.sources.map(s => s.origin))]; Source { required property string modelData; origin: modelData } }
                Tag { visible: tile.modelData.isInstalled; text: "Installed"; strong: true; tint: Theme.accent }
                Label { height: 20; visible: !!tile.modelData.rating || !!tile.modelData.note; text: tile.modelData.rating ? `★ ${tile.modelData.rating.stars}` : tile.modelData.note ?? ""; color: Theme.textMuted; font.pixelSize: 11 } } }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: root.show(tile.modelData) }
    }
    Item {
        id: browse
        anchors.fill: parent; visible: !Nav.item
        Field { id: find; width: Math.min(420, parent.width * 0.5); height: 36; icon: "search"; hint: root.from === "aur" ? "Search the AUR" : root.from === "packages" ? "Search every package" : "Search applications to install"; input.onTextChanged: typing.restart() }
        Choice { anchors.right: parent.right; y: 4; value: root.from; options: [["all", "Applications"], ...(Store.tools.flatpak ? [["repo", "Repositories"], ["flatpak", "Flatpak"]] : []), ["packages", "All packages"], ["aur", "AUR"]]; onPicked: v => root.from = v }
        Flow { id: cats; y: 48; width: parent.width; spacing: 6; visible: !["aur", "packages"].includes(root.from); Repeater { model: ["Development", "Gaming", "Multimedia", "Graphics", "Internet", "Productivity", "Education", "Utilities", "System Tools"]; Chip { required property string modelData; text: modelData; on: root.category === modelData; onClicked: root.category = on ? "" : modelData } } }
        Note { id: warn; y: 50; visible: root.from === "aur"; text: "AUR packages are made by other users and are not checked by CachyOS or Arch. You see the full recipe before anything is built."; color: Theme.textMuted }
        Note { y: 50; visible: root.from === "packages"; text: "Every package in the official repositories, including command line tools and libraries." }
        Flickable {
            id: front
            anchors { fill: parent; topMargin: 90 } visible: root.home; contentHeight: shelves.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: shelves
                width: parent.width - 10; spacing: 18
                Repeater {
                    model: root.home && !["aur", "packages"].includes(root.from) ? root.featured ?? [] : []
                    Column {
                        id: shelf
                        required property var modelData
                        width: shelves.width; spacing: 8
                        Item { width: parent.width; height: 26; Head { text: shelf.modelData.name } Chip { anchors.right: parent.right; implicitHeight: 24; text: "See all"; onClicked: root.category = shelf.modelData.name } }
                        Grid { id: g; columns: Math.max(1, Math.floor(shelves.width / 290)); spacing: 10; Repeater { model: shelf.modelData.apps.slice(0, g.columns * 2); Tile { width: (shelves.width - (g.columns - 1) * 10) / g.columns } } }
                    }
                }
            }
        }
        Scroll { view: front }
        Empty { anchors.centerIn: parent; visible: root.home && !root.featured && !["aur", "packages"].includes(root.from); busy: true; icon: "progress_activity"; text: "Reading the catalogue. The first time takes a few seconds." }
        GridView {
            id: grid
            anchors { fill: parent; topMargin: 90 } visible: !root.home; clip: true; boundsBehavior: Flickable.StopAtBounds
            readonly property int across: Math.max(1, Math.floor(width / 290)); cellWidth: Math.floor((width - 8) / across); cellHeight: 94
            model: ScriptModel { values: root.results ?? []; objectProp: "key" }
            delegate: Item { id: cell; required property var modelData; width: grid.cellWidth; height: 94; Tile { modelData: cell.modelData; width: parent.width - 10 } }
        }
        Scroll { view: grid }
        Empty { anchors.centerIn: parent; visible: !root.home && root.results !== null && !root.results.length; icon: "search_off"; text: root.from === "all" ? "Nothing found. Try All packages or the AUR." : "Nothing found" }
    }
    Page {
        anchors.fill: parent; visible: !!Nav.item && !!root.d
        Chip { icon: "arrow_back"; text: "Back"; onClicked: Nav.item = "" }
        Item {
            width: parent.width; height: 84
            StoreIcon { size: 76; icon: root.d?.icon ?? "" }
            Column { x: 94; width: parent.width - 94; spacing: 4; Label { width: parent.width; height: 32; text: root.d?.name ?? ""; font { family: "Inter Display"; pixelSize: 24; weight: Font.DemiBold } } Label { width: parent.width; text: root.d?.summary ?? ""; color: Theme.textMuted }
                Label { visible: !!root.d?.rating; text: root.d?.rating ? `★ ${root.d.rating.stars} from ${root.d.rating.count} ratings on GNOME's review service` : ""; color: Theme.textFaint; font.pixelSize: 12 } }
        }
        Card {
            spacing: 4; Head { text: (root.d?.sources.length ?? 0) > 1 ? "Choose where to get it" : "Get it" }
            Repeater {
                model: root.d?.sources ?? []
                Row2 { id: s; required property var modelData; x: -8; width: parent.width + 16; clickable: root.d.sources.length > 1; chosen: clickable && root.chosen === modelData.key; onClicked: root.chosen = modelData.key
                    symbol: modelData.source === "flatpak" ? "layers" : "verified"; title: modelData.source === "flatpak" ? `Flatpak from ${modelData.remote}` : `Official ${Api.sources[modelData.origin]} package`
                    note: modelData.source === "flatpak" ? "Runs in a sandbox, updates separately from the system" : `${modelData.pkg} ${modelData.version}  ·  ${Api.size(modelData.download)} download, ${Api.size(modelData.size)} installed`
                    Tag { anchors.verticalCenter: parent.verticalCenter; visible: s.modelData.isInstalled; text: "Installed"; strong: true; tint: Theme.accent }
                    Chip { visible: !s.modelData.isInstalled; on: s.modelData.key === root.chosen; icon: "download"; text: "Install"; onClicked: root.get(s.modelData) }
                    Chip { visible: s.modelData.isInstalled && s.modelData.source === "repo"; text: "Open details"; onClicked: { const a = Store.apps.find(a => a.pkg === s.modelData.pkg); Nav.item = ""; if (a) Nav.open(a.id, ""); else Nav.find("packages", s.modelData.pkg); } } }
            }
        }
        Card {
            visible: (root.d?.screenshots.length ?? 0) > 0
            Image { id: pic; width: parent.width; height: Math.min(420, width * 0.56); fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize.width: 1400; source: root.d?.screenshots[root.shot] ?? ""
                Label { anchors.centerIn: parent; visible: pic.status !== Image.Ready; text: pic.status === Image.Error ? "This picture could not be loaded" : "Loading"; color: Theme.textFaint } }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6; visible: (root.d?.screenshots.length ?? 0) > 1; Repeater { model: root.d?.screenshots.length ?? 0; Chip { required property int index; text: index + 1; implicitWidth: 28; on: root.shot === index; onClicked: root.shot = index } } }
        }
        Card { visible: !!root.d?.description; Head { text: "About" } Note { text: root.d?.description ?? ""; font.pixelSize: 13 } }
        Card { spacing: 4; Head { text: "Details" } Fact { title: "Developer"; text: root.d?.developer ?? "" } Fact { title: "Licence"; text: root.d?.licence ?? "" } Fact { title: "Website"; text: root.d?.url ?? "" } Fact { title: "Categories"; text: (root.d?.categories ?? []).join(", ") } Fact { title: "What is new"; text: root.d?.news ?? "" } }
    }
}
