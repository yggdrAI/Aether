import QtQuick
import qs.components
import qs.core

// Horizontal bars with their names and values written out. rows: [{ name, size, text?, icon? }]
Column {
    id: root
    property var rows: []
    property real most: Math.max(1, ...rows.map(r => r.size))
    property bool icons: false
    property bool clickable: false
    signal picked(var row)
    spacing: 2
    Repeater {
        model: root.rows
        Rectangle {
            id: row
            required property var modelData
            width: root.width; height: 34; radius: 9; color: hover.hovered && root.clickable ? Theme.surfaceHover : "transparent"
            HoverHandler { id: hover }
            MouseArea { anchors.fill: parent; enabled: root.clickable; onClicked: root.picked(row.modelData) }
            AppIcon { visible: root.icons; x: 6; anchors.verticalCenter: parent.verticalCenter; implicitSize: 22; icon: row.modelData.icon ?? "" }
            Label { x: root.icons ? 38 : 8; width: 150; height: 34; text: row.modelData.name; font.pixelSize: 12 }
            Item {
                x: root.icons ? 196 : 166; width: parent.width - x - 84; height: 34
                Rectangle { y: 13; height: 8; radius: 4; color: Theme.accent; opacity: hover.hovered ? 1 : 0.82; width: row.modelData.size > 0 ? Math.max(4, parent.width * row.modelData.size / root.most) : 0; Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } } }
            }
            Label { anchors { right: parent.right; rightMargin: 8 } height: 34; text: row.modelData.text ?? Api.size(row.modelData.size); color: Theme.textMuted; font.pixelSize: 12 }
        }
    }
}
