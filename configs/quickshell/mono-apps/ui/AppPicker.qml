import QtQuick
import qs.components
import qs.core

// Find an application and pick it. With "chosen" it shows several as selected.
Column {
    id: root
    property bool open: false
    property var exclude: []
    property var chosen: []
    signal picked(string id)
    visible: open; spacing: 8
    onOpenChanged: if (open) find.input.forceActiveFocus()
    Field { id: find; width: 260; icon: "search"; hint: "Find an application" }
    Flow {
        width: parent.width; spacing: 6
        Repeater {
            model: { if (!root.open) return []; const q = find.current.trim().toLowerCase(); return Store.apps.filter(a => a.visible && !root.exclude.includes(a.id) && a.name.toLowerCase().includes(q)).sort((a, b) => root.chosen.includes(b.id) - root.chosen.includes(a.id) || a.name.localeCompare(b.name)); }
            Rectangle {
                id: t
                required property var modelData
                readonly property bool on: root.chosen.includes(modelData.id)
                width: row.implicitWidth + 20; height: 34; radius: 10; color: on ? Theme.surfaceActive : tap.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: on ? Theme.accent : Theme.border }
                Row { id: row; x: 10; spacing: 8; AppIcon { anchors.verticalCenter: parent.verticalCenter; implicitSize: 20; icon: t.modelData.icon } Label { height: 34; text: t.modelData.name; textFormat: Text.PlainText; font.pixelSize: 12 } }
                MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: root.picked(t.modelData.id) }
            }
        }
    }
}
