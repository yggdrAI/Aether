import QtQuick
import qs.components

// Title, a line about the state, and a switch if there is something to switch
Item {
    id: root
    property string title
    property string detail
    property bool on: false
    property bool switchable: true
    signal toggled()
    width: parent?.width ?? 0; height: 38
    Label { x: 4; height: 18; text: root.title; font { pixelSize: 13; weight: Font.DemiBold } }
    Label { x: 4; y: 19; width: parent.width - (root.switchable ? 60 : 8); height: 17; text: root.detail; font.pixelSize: 11; color: Theme.textMuted; textFormat: Text.PlainText }
    Switch { visible: root.switchable; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } tint: Tone.on; on: root.on; onToggled: root.toggled() }
}
