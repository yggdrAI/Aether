import QtQuick

// A few choices side by side: [[value, text, icon], ...]
Rectangle {
    id: root
    property var options: []
    property var value
    signal chosen(var value)
    implicitHeight: 34; radius: 12; color: Theme.surface; border { width: 1; color: Theme.border }
    readonly property real cell: (width - 6) / Math.max(1, options.length)
    readonly property int at: options.findIndex(o => o[0] === value)
    activeFocusOnTab: true
    Keys.onLeftPressed: if (at > 0) chosen(options[at - 1][0])
    Keys.onRightPressed: if (at < options.length - 1) chosen(options[at + 1][0])
    Ring {}
    Rectangle {
        visible: root.at >= 0; x: 3 + root.at * root.cell; y: 3; width: root.cell; height: parent.height - 6; radius: 9; color: Theme.accent
        Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
    }
    Repeater {
        model: root.options
        Item {
            id: one
            required property var modelData
            required property int index
            readonly property bool on: root.at === index
            x: 3 + index * root.cell; y: 3; width: root.cell; height: root.height - 6
            Rectangle { anchors.fill: parent; radius: 9; color: Theme.surfaceHover; visible: mouse.containsMouse && !one.on }
            Row {
                anchors.centerIn: parent; spacing: 5
                Icon { visible: !!one.modelData[2]; name: one.modelData[2] ?? ""; size: 16; height: 20; fill: one.on ? 1 : 0; color: one.on ? Theme.accentInk : Theme.textMuted }
                Label { visible: !!one.modelData[1]; text: one.modelData[1] ?? ""; height: 20; font.pixelSize: 11; color: one.on ? Theme.accentInk : Theme.text }
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.chosen(one.modelData[0]) }
        }
    }
}
