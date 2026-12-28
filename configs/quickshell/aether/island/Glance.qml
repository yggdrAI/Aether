import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.status

// Nothing goes on: the time, and what there is to know
Item {
    id: root
    property var d: null
    property bool shown: true
    implicitWidth: 320; implicitHeight: 92
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.shown }
    Words { x: 24; y: 17; text: Qt.formatTime(clock.date, Settings.clock === "12" ? "h:mm" : "HH:mm"); font { pixelSize: 36; weight: Font.Light } }
    Words { x: 26; y: 62; text: Qt.formatDate(clock.date, "dddd, d MMMM"); color: Tint.w(0.58); font { pixelSize: 12; weight: Font.Medium } }
    Column {
        anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } spacing: 9
        Row { visible: Power.present; anchors.right: parent.right; spacing: 8; Words { text: Power.percent + " %"; font.pixelSize: 12 } BatteryGlyph { anchors.verticalCenter: parent.verticalCenter; color: Power.critical ? Tint.red : Power.low ? Tint.amber : Tint.w(0.95) } }
        Row { anchors.right: parent.right; spacing: 8; Words { width: Math.min(implicitWidth, 96); text: Net.wired ? "Ethernet" : Net.network?.name ?? "Offline"; font.pixelSize: 12 } Glyph { size: 15; name: Net.line; anchors.verticalCenter: parent.verticalCenter } }
        Row { visible: Notifs.unread > 0; anchors.right: parent.right; spacing: 8; Words { text: Notifs.unread + " unread"; font.pixelSize: 12 } Glyph { size: 14; name: "bell"; anchors.verticalCenter: parent.verticalCenter } }
    }
}
