import QtQuick
import Quickshell
import qs.components
import qs.core

// Small window for looking something up: type, read, Escape
Rectangle {
    id: root
    property var found: null
    property bool all: false
    property int at: 0
    signal full(string id)
    readonly property var list: (found ? found.map(i => Store.byId[i]).filter(i => i) : Store.items).filter(i => i.on && (all || i.src !== "app"))
    color: Theme.glass; focus: true
    onListChanged: at = 0
    function look(): void { const q = find.current; if (!q.trim()) found = null; else Api.call("search", { text: q }, r => { if (q === find.current) found = r; }); }
    Component.onCompleted: find.input.forceActiveFocus()
    Field { id: find; x: 14; y: 14; width: parent.width - 28; implicitHeight: 40; icon: "search"; hint: "What do you want to do?"; onCurrentChanged: root.look()
        Keys.onPressed: e => { if (e.key === Qt.Key_Down) { root.at = Math.min(root.list.length - 1, root.at + 1); e.accepted = true; } else if (e.key === Qt.Key_Up) { root.at = Math.max(0, root.at - 1); e.accepted = true; } else if (e.key === Qt.Key_Return && root.list[root.at]) { root.full(root.list[root.at].id); e.accepted = true; } else if (e.key === Qt.Key_Escape) { Qt.quit(); e.accepted = true; } view.positionViewAtIndex(root.at, ListView.Contain); } }
    ListView { id: view; x: 8; y: 64; width: parent.width - 16; height: parent.height - 112; clip: true; model: root.list; spacing: 1; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
        delegate: Item2 { required property var modelData; required property int index; width: view.width - 8; plain: true; item: modelData; chosen: root.at === index; onClicked: root.at = index; onDoubled: root.full(modelData.id) }
        Scroll { view: view } }
    Row { x: 14; anchors { bottom: parent.bottom; bottomMargin: 12 } spacing: 6; Chip { text: "In applications too"; on: root.all; onClicked: root.all = !root.all } }
    Row { anchors { right: parent.right; rightMargin: 14; bottom: parent.bottom; bottomMargin: 12 } spacing: 6; Chip { icon: "open_in_full"; text: "Open Aether Keys"; onClicked: root.full("") } }
}
