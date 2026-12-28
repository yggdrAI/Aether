import QtQuick
import Quickshell
import qs.components
import qs.popup

// The month; left and right arrow keys turn the pages
Column {
    id: root
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date today: clock.date
    property int offset: 0
    readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    readonly property int lead: (first.getDay() + 6) % 7
    readonly property real cell: width / 7
    function turn(n: int): void { offset += n; }
    spacing: 6
    Item {
        width: parent.width; height: 30
        Label { x: 8; height: 30; text: Qt.formatDate(root.first, "MMMM yyyy"); font { pixelSize: 14; weight: Font.DemiBold } }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            Tap { icon: "chevron-left"; label: "Previous month"; onClicked: root.offset-- }
            Tap { icon: "calendar"; size: 14; label: "This month"; enabled: root.offset !== 0; onClicked: root.offset = 0 }
            Tap { icon: "chevron-right"; label: "Next month"; onClicked: root.offset++ }
        }
    }
    Grid {
        columns: 7
        Repeater {
            model: ["M", "T", "W", "T", "F", "S", "S"]
            Label { required property string modelData; width: root.cell; height: 26; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.textFaint; font.pixelSize: 11 }
        }
        Repeater {
            model: 42
            Item {
                id: day
                required property int index
                readonly property date date: new Date(root.first.getFullYear(), root.first.getMonth(), index - root.lead + 1)
                readonly property bool isToday: date.toDateString() === root.today.toDateString()
                readonly property bool inMonth: date.getMonth() === root.first.getMonth()
                width: root.cell; height: 34
                Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: day.isToday ? Tone.on : "transparent" }
                Label { anchors.centerIn: parent; text: day.date.getDate(); font.pixelSize: 12; color: day.isToday ? Theme.accentInk : Theme.text; opacity: day.inMonth || day.isToday ? 1 : 0.35 }
            }
        }
    }
}
