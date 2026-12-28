import QtQuick
import qs.components
import qs.core

// One application out of the installed ones
Column {
    id: root
    property string value
    signal picked(string id)
    readonly property var now: Store.catalog.apps.find(a => a.id === value) ?? null
    property bool open: !value
    spacing: 8
    Row { visible: !!root.now && !root.open; spacing: 8; AppIcon { implicitSize: 26; icon: root.now?.icon ?? "" } Label { height: 28; text: root.now?.name ?? "" } Chip { text: "Choose another"; onClicked: root.open = true } }
    Field { id: find; visible: root.open; width: 260; icon: "search"; hint: "Find an application" }
    Flow {
        visible: root.open; width: parent.width; spacing: 6
        Repeater {
            model: root.open ? Store.catalog.apps.filter(a => a.name.toLowerCase().includes(find.current.trim().toLowerCase())).slice(0, 24) : []
            Rectangle { id: t; required property var modelData; width: r.implicitWidth + 20; height: 32; radius: 10; color: tap.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: root.value === modelData.id ? Theme.accent : Theme.border }
                Row { id: r; x: 10; spacing: 8; AppIcon { anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; icon: t.modelData.icon } Label { height: 32; text: t.modelData.name; font.pixelSize: 12 } }
                MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onClicked: { root.open = false; root.picked(t.modelData.id); } } }
        }
    }
}
