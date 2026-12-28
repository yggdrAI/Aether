import QtQuick
import Quickshell
import qs.components
import qs.services

Overlay {
    id: root
    name: "clipboard"
    readonly property var results: { const q = input.text.toLowerCase(); return q ? Clipboard.items.filter(i => i.preview.toLowerCase().includes(q)) : Clipboard.items; }
    function pick(i: int): void { if (results[i]) { Clipboard.copy(results[i].id); Ui.close(); } }
    onOpenChanged: if (open) { input.text = ""; Clipboard.refresh(); list.currentIndex = 0; input.forceActiveFocus(); }
    onResultsChanged: list.currentIndex = 0
    implicitWidth: 580; implicitHeight: 620
    Glass {
        part: "dialogs"
        anchors.centerIn: parent; width: 500; height: 540
        scale: 1 - 0.04 * root.away; opacity: root.progress
        radius: Theme.radiusLarge
        Rectangle {
            x: 16; y: 16; width: parent.width - 116; height: 42; radius: Theme.radius; color: Theme.surface
            border { width: 1; color: Theme.border }
            Icon { x: 12; height: 42; name: "content_paste_search"; color: Theme.textMuted }
            Label { x: 40; height: 42; text: "Search clipboard"; color: Theme.textFaint; visible: !input.text }
            TextInput {
                id: input
                x: 40; width: parent.width - 52; height: 42; clip: true; verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; font { family: Theme.font; pixelSize: 13 }
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onReturnPressed: root.pick(list.currentIndex)
                Keys.onEscapePressed: Ui.close()
                Keys.onDeletePressed: if (root.results[list.currentIndex]) Clipboard.remove(root.results[list.currentIndex].line)
            }
        }
        PillButton { anchors { right: parent.right; rightMargin: 16 } y: 22; text: "Clear all"; onClicked: Clipboard.clear() }
        ListView {
            id: list
            x: 16; y: 70; width: parent.width - 32; height: parent.height - 86
            clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds; highlightMoveDuration: Theme.fast
            model: ScriptModel { values: root.results; objectProp: "id" }
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool current: ListView.isCurrentItem
                width: list.width; height: modelData.image ? 76 : 44; radius: 12
                color: current ? Theme.surfaceActive : Theme.surface
                Image { visible: !!row.modelData.image; x: 8; y: 8; width: 96; height: 60; source: row.modelData.image; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(192, 120); asynchronous: true }
                Label { x: row.modelData.image ? 116 : 14; width: parent.width - x - 44; height: parent.height; text: row.modelData.preview; font.pixelSize: 12; color: row.current ? Theme.text : Theme.textMuted; textFormat: Text.PlainText; maximumLineCount: 1 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: list.currentIndex = row.index; onClicked: root.pick(row.index) }
                BarButton { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } visible: row.current; onClicked: Clipboard.remove(row.modelData.line); Icon { name: "delete"; size: 16; height: 28 } }
            }
            Label { anchors.centerIn: parent; visible: !list.count; text: input.text ? "No matches" : "Nothing copied yet"; color: Theme.textFaint }
        }
    }
}
