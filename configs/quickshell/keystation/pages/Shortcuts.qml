import QtQuick
import qs.components
import qs.core
import qs.ui

Item {
    id: root
    property string order: "cat"
    property var found: null   // ids from a search, best first
    readonly property var list: {
        let l = found ? found.map(i => Store.byId[i]).filter(i => i) : Store.items;
        l = l.filter(i => Store.passes(i, Nav.filter) && (!Nav.cat || i.cat === Nav.cat) && (!Nav.app || i.app === Nav.app));
        if (order === "name" && !found) l = [...l].sort((a, b) => a.name.localeCompare(b.name));
        else if (order === "keys" && !found) l = [...l].sort((a, b) => (a.say || "~").localeCompare(b.say || "~"));
        else if (order === "time" && !found) l = [...l].sort((a, b) => b.time - a.time);
        else if (!found) l = [...l].sort((a, b) => group(a).localeCompare(group(b), undefined, { numeric: true }));
        return l;
    }
    function group(i: var): string { return i.src === "app" ? "2 " + i.appName : i.src === "system" ? "1 " + i.appName : "0 " + String(Store.cats.indexOf(i.cat)).padStart(2, "0") + i.cat; }
    readonly property var item: Store.byId[Nav.sel] ?? null
    function look(): void { if (!Nav.search.trim()) found = null; else { const q = Nav.search; Api.call("search", { text: q }, r => { if (q === Nav.search) found = r; }); } }
    function step(d: int): void { const i = list.findIndex(x => x.id === Nav.sel); const n = Math.max(0, Math.min(list.length - 1, i + d)); if (list[n]) { Nav.sel = list[n].id; view.positionViewAtIndex(n, ListView.Contain); } }
    function reveal(): void { const i = list.findIndex(x => x.id === Nav.sel); if (i >= 0) view.positionViewAtIndex(i, ListView.Center); }
    Component.onCompleted: { look(); Qt.callLater(reveal); }
    Connections { target: Nav; function onSearchChanged() { root.look(); } }
    Connections { target: Store; function onFresh() { root.look(); } }
    Keys.onDownPressed: step(1)
    Keys.onUpPressed: step(-1)
    readonly property real wide: width - (item ? 356 : 0)
    Flow {
        id: bar
        width: root.wide; spacing: 6
        Repeater { model: Store.filters; Chip { required property var modelData; text: modelData[1]; on: Nav.filter === modelData[0]; onClicked: { Nav.filter = modelData[0]; Nav.sel = ""; } } }
        Chip { visible: Nav.cat !== ""; icon: "close"; text: Nav.cat; onClicked: Nav.cat = "" }
        Chip { visible: Nav.app !== ""; icon: "close"; text: Store.items.find(i => i.app === Nav.app)?.appName ?? Nav.app; onClicked: Nav.app = "" }
        Chip { icon: "category"; text: "Category"; visible: Nav.cat === ""; on: cats.visible; onClicked: cats.visible = !cats.visible }
        Chip { icon: "sort"; visible: !root.found; text: ({ cat: "By group", name: "By name", keys: "By keys", time: "Latest first" })[root.order]; onClicked: root.order = ({ cat: "name", name: "keys", keys: "time", time: "cat" })[root.order] }
    }
    Flow { id: cats; visible: false; anchors { top: bar.bottom; topMargin: 8 } width: root.wide; spacing: 6; Repeater { model: Store.cats; Chip { required property string modelData; icon: Store.icons[modelData]; text: modelData; onClicked: { Nav.cat = modelData; cats.visible = false; } } } }
    ListView {
        id: view
        anchors { top: cats.visible ? cats.bottom : bar.bottom; topMargin: 10; bottom: parent.bottom } width: root.wide; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 300; reuseItems: true
        model: root.list
        delegate: Column {
            id: d
            required property var modelData
            required property int index
            width: view.width - 10
            readonly property bool head: root.order === "cat" && !root.found && (index === 0 || root.group(root.list[index - 1] ?? modelData) !== root.group(modelData))
            Label { visible: d.head; height: visible ? 34 : 0; leftPadding: 10; topPadding: 8; text: d.modelData.src === "hypr" ? d.modelData.cat : d.modelData.appName; font { pixelSize: 12; weight: Font.DemiBold } color: Theme.textMuted }
            Item2 { item: d.modelData; chosen: Nav.sel === d.modelData.id; onClicked: Nav.sel = Nav.sel === d.modelData.id ? "" : d.modelData.id; onDoubled: if (d.modelData.editable) Nav.edit = { mode: "edit", item: d.modelData } }
        }
        Scroll { view: view }
    }
    Empty { anchors.centerIn: view; visible: Store.ready && !root.list.length; icon: "search_off"; text: Nav.search ? "Nothing fits that. Try another word, or keys such as super+s." : "Nothing here" }
    Detail { visible: !!root.item; anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 340; item: root.item ?? ({}) }
}
