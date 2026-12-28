import QtQuick
import qs.components

// Title, percentage, mute button and slider: volume, microphone, brightness
Item {
    id: root
    property string title
    property string icon
    property string words
    property real value: 0
    property bool dim: false
    property color tint: Theme.ink(0.72)
    signal moved(real value)
    signal pressed() // the icon
    width: parent?.width ?? 0; height: 44
    Label { x: 4; width: parent.width - 80; height: 16; text: root.title; textFormat: Text.PlainText; font { pixelSize: 12; weight: Font.DemiBold } }
    Percent { anchors { right: parent.right; rightMargin: 4 } text: root.words || Math.round(root.value * 100) + "%" }
    Tap { y: 18; icon: root.icon; label: root.title; tint: root.dim ? Theme.textFaint : Theme.textMuted; onClicked: root.pressed() }
    Fader { x: 34; y: 22; width: parent.width - 40; label: root.title; tint: root.tint; value: root.value; dim: root.dim; onMoved: v => root.moved(v) }
}
