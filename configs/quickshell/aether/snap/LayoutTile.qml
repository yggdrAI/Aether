import QtQuick
import qs.components
import qs.services

// Miniature of a layout. Every zone is a button: it puts the window exactly there.
Item {
    id: root
    required property var layout
    property int current: -1 // zone picked with the keyboard
    signal chosen(int zone)
    signal entered(int zone)
    width: 96; height: 60
    Repeater {
        model: root.layout.zones
        Rectangle {
            id: zone
            required property var modelData
            required property int index
            readonly property bool lit: root.current === index
            x: modelData[0] * root.width + 1.5; y: modelData[1] * root.height + 1.5
            width: modelData[2] * root.width - 3; height: modelData[3] * root.height - 3
            radius: 6
            color: lit ? Theme.accent : Theme.ink(0.10)
            border { width: 1; color: lit ? "transparent" : Theme.ink(0.14) }
            scale: mouse.pressed ? 0.95 : 1
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Behavior on scale { NumberAnimation { duration: Theme.fast } }
            MouseArea { id: mouse; anchors.fill: parent; anchors.margins: -1.5; hoverEnabled: true; onPositionChanged: root.entered(zone.index); onEntered: root.entered(zone.index); onClicked: root.chosen(zone.index) }
        }
    }
    Rectangle { // forget a saved layout
        visible: root.layout.saved !== undefined && (over.hovered || bin.containsMouse)
        x: root.width - 13; y: -5; width: 18; height: 18; radius: 9; color: Theme.red
        Icon { anchors.centerIn: parent; name: "close"; size: 12; color: Theme.inverse }
        MouseArea { id: bin; anchors.fill: parent; hoverEnabled: true; onClicked: Snap.remove(root.layout.saved) }
    }
    HoverHandler { id: over }
}
