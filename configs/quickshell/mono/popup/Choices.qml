import QtQuick
import qs.components

// A few choices side by side: [[value, text, icon], ...]
Rectangle {
    id: root
    property var options: []
    property var value
    signal chosen(var value)
    width: parent?.width ?? 0; height: 32; radius: 10; color: Theme.ink(0.06)
    readonly property real cell: (width - 4) / Math.max(1, options.length)
    readonly property int at: options.findIndex(o => o[0] === value)
    activeFocusOnTab: true
    Keys.onLeftPressed: if (at > 0) chosen(options[at - 1][0])
    Keys.onRightPressed: if (at < options.length - 1) chosen(options[at + 1][0])
    Ring {}
    Rectangle {
        visible: root.at >= 0; x: 2 + root.at * root.cell; y: 2; width: root.cell; height: 28; radius: 8; color: Theme.ink(0.13)
        Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
    }
    Repeater {
        model: root.options
        Item {
            id: one
            required property var modelData
            required property int index
            readonly property bool on: root.at === index
            x: 2 + index * root.cell; y: 2; width: root.cell; height: 28
            Row {
                anchors.centerIn: parent; spacing: 4
                Lucide { anchors.verticalCenter: parent.verticalCenter; name: one.modelData[2]; size: 12; color: one.on ? Tone.on : Theme.textMuted }
                Label { text: one.modelData[1]; height: 28; font.pixelSize: 11; color: one.on || mouse.containsMouse ? Theme.text : Theme.textMuted }
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.chosen(one.modelData[0]) }
        }
    }
}
