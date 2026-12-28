import QtQuick
import qs.components

// The status bar's solid icons; what they do not have comes filled from Material Symbols
Item {
    id: root
    property string name
    property real size: 16
    property color color: Tint.w(0.95)
    readonly property bool own: solid.paths[name] !== undefined
    implicitWidth: size; implicitHeight: size
    Solid { id: solid; visible: root.own; anchors.fill: parent; size: root.size; name: root.own ? root.name : ""; color: root.color; soft: true }
    Icon { visible: !root.own; anchors.centerIn: parent; name: root.own ? "" : root.name; size: Math.round(root.size * 1.16); fill: 1; color: root.color }
}
