import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

Item {
    id: root
    property var mine: []
    property var results: null
    property var r: null
    property bool busy: false
    property int file: 0
    function load(): void { Api.call("aur.installed", null, x => mine = x); }
    function search(): void { const q = find.current.trim(); if (q.length < 2) { results = null; return; } busy = true; Api.call("aur.search", { q }, x => { busy = false; if (q === find.current.trim()) results = x; }, e => { busy = false; results = []; Nav.say(e, true); }); }
    function open(n: string): void { busy = true; Api.call("aur.recipe", { name: n }, x => { busy = false; file = 0; r = x; }, e => { busy = false; Nav.say(e, true); }); }
    Component.onCompleted: { load(); if (Nav.search) { find.input.text = Nav.search; open(Nav.search); Nav.search = ""; } find.input.forceActiveFocus(); }
    Connections { target: Api; function onChanged() { root.load(); } }
    Timer { id: typing; interval: 450; onTriggered: root.search() }
    Item {
        anchors.fill: parent; visible: !root.r
        Field { id: find; width: Math.min(420, parent.width * 0.5); height: 36; icon: "search"; hint: "Search the AUR"; input.onTextChanged: typing.restart() }
        Label { anchors.right: parent.right; height: 36; color: Theme.textFaint; font.pixelSize: 12; text: Store.tools.aur ? `Builds with ${Store.tools.aur}` : "Builds with makepkg" }
        Card { id: warn; y: 48; Row { spacing: 12; Icon { name: "warning"; size: 20; color: Theme.red } Note { width: warn.width - 70; color: Theme.text; text: "AUR packages are uploaded by other users. Building one runs its scripts with access to your files, so read the recipe first. Nothing is built until you approve it." } } }
        ListView {
            id: list
            anchors { fill: parent; topMargin: warn.y + warn.height + 12; rightMargin: 8 } clip: true; boundsBehavior: Flickable.StopAtBounds
            header: Label { height: 30; color: Theme.textFaint; font.pixelSize: 12; text: root.results ? `${root.results.length} results` : root.mine.length ? "Installed from the AUR, or built by you" : "" }
            model: ScriptModel { values: root.results ?? root.mine; objectProp: "name" }
            delegate: Row2 { id: l; required property var modelData; width: list.width; title: modelData.name; note: modelData.desc || " "; symbol: "deployed_code"; onClicked: root.open(modelData.name)
                Tag { anchors.verticalCenter: parent.verticalCenter; visible: !!l.modelData.outdated; text: "Out of date"; strong: true; tint: Theme.red } Tag { anchors.verticalCenter: parent.verticalCenter; visible: !l.modelData.maintainer; text: "No maintainer"; strong: true; tint: Theme.red } Tag { anchors.verticalCenter: parent.verticalCenter; visible: l.modelData.isInstalled; text: "Installed" }
                Label { height: 28; text: l.modelData.version; color: Theme.textFaint; font.pixelSize: 11 } Label { height: 28; width: 76; horizontalAlignment: Text.AlignRight; text: `${l.modelData.votes} votes`; color: Theme.textMuted; font.pixelSize: 11 } }
        }
        Scroll { view: list }
        Empty { anchors.centerIn: parent; visible: root.busy || (root.results ? !root.results.length : !root.mine.length); busy: root.busy; icon: root.busy ? "progress_activity" : root.results ? "search_off" : "groups"; text: root.busy ? "Asking the AUR" : root.results ? "Nothing found" : "You have no AUR packages. Search above to find some." }
    }
    Page {
        anchors.fill: parent; visible: !!root.r
        Chip { icon: "arrow_back"; text: "Back"; onClicked: root.r = null }
        Item { width: parent.width; height: 62
            Column { width: parent.width - acts.width - 16; spacing: 3; Label { width: parent.width; text: root.r?.name ?? ""; font { family: "Inter Display"; pixelSize: 22; weight: Font.DemiBold } } Label { width: parent.width; text: root.r?.desc ?? ""; color: Theme.textMuted } }
            Row { id: acts; anchors.right: parent.right; spacing: 6
                Chip { implicitHeight: 34; icon: "open_in_new"; text: "AUR page"; onClicked: Store.openPath(root.r.page) } Chip { implicitHeight: 34; visible: !!root.r?.isInstalled; danger: true; icon: "delete"; text: "Remove"; onClicked: Api.plan("plan.remove", { pk: [root.r.name] }) }
                Chip { implicitHeight: 34; on: true; icon: "construction"; text: root.r?.isInstalled ? root.r.installedVersion === root.r.version ? "Build again" : "Update" : "Review and build"; onClicked: Api.plan("aur.install", { pk: [root.r.name] }) } } }
        Card { spacing: 4; Fact { title: "Version"; text: root.r?.version ?? "" } Fact { title: "Maintainer"; text: root.r ? root.r.maintainer || "Nobody. Be extra careful." : "" } Fact { title: "Popularity"; text: root.r ? `${root.r.votes} votes, popularity ${root.r.popularity}` : "" } Fact { title: "Last changed"; text: root.r ? Api.when(root.r.modified) : "" } Fact { title: "Marked out of date"; text: root.r?.outdated ? Api.when(root.r.outdated) : "" } Fact { title: "Needs"; text: (root.r?.depends ?? []).join(", ") } Fact { title: "To build"; text: (root.r?.makedepends ?? []).join(", ") } Fact { title: "Downloads from"; text: (root.r?.sources ?? []).join("\n") } }
        Card { visible: (root.r?.flags.length ?? 0) > 0; spacing: 4; Head { text: "Worth a closer look" } Note { text: (root.r?.flags ?? []).map(f => "•  " + f).join("\n"); color: Theme.text } Note { text: "Often harmless, but these are the lines to read. Finding nothing here would not prove a recipe safe."; color: Theme.textFaint } }
        Card { Head { text: "Recipe" } Flow { width: parent.width; spacing: 6; Repeater { model: root.r?.files ?? []; Chip { required property var modelData; required property int index; text: modelData.name; on: root.file === index; onClicked: root.file = index } } } Code { width: parent.width; height: 420; text: root.r?.files[root.file]?.text ?? "" } }
        Card { visible: !!root.r?.log; Head { text: "Recent changes to the recipe" } Code { width: parent.width; height: 160; text: root.r?.log ?? "" } }
    }
}
