import QtQuick
import qs.components
import qs.services
import qs.status

// Battery, network, Bluetooth, headphones, a finished download, a warning: icon, what, and how it stands
Item {
    id: root
    property var d: null
    property bool shown: true
    readonly property string kind: d?.kind ?? ""
    readonly property bool cell: kind === "battery"
    readonly property bool weak: cell && Power.low
    readonly property string title: cell ? (weak ? Power.critical ? "Battery almost empty" : "Battery low" : Power.status) : kind === "download" ? (d?.file ?? "").split("/").pop() : d?.title ?? ""
    readonly property string sub: cell ? Power.percent + " %" : kind === "download" ? "Downloaded" : d?.sub ?? ""
    readonly property string icon: kind === "wifi" ? (d?.title === "Ethernet" ? "ethernet-port" : d?.sub === "Off" ? "wifi-off" : d?.bad ? "wifi-zero" : "wifi") : kind === "download" ? "download_done" : kind === "warning" ? "warning" : kind === "output" ? (d?.icon || "speaker") : /head|audio/.test(d?.icon ?? "") ? "headphones" : "bluetooth"
    implicitWidth: Math.round(Math.min(400, 44 + Math.min(220, first.implicitWidth) + 18 + second.width + 16)); implicitHeight: 36
    Glyph { visible: !root.cell; x: 14; size: 17; anchors.verticalCenter: parent.verticalCenter; name: root.icon; color: root.kind === "warning" ? Tint.amber : root.d?.bad ? Tint.w(0.5) : Tint.ice }
    BatteryGlyph { visible: root.cell; x: 11; anchors.verticalCenter: parent.verticalCenter; color: Power.critical ? Tint.red : root.weak ? Tint.amber : Power.plugged ? Tint.ice : Tint.w(0.95) }
    Words { id: first; x: 44; width: root.width - 44 - 18 - second.width - 15; height: parent.height; text: root.title; font.pixelSize: 12; elide: root.kind === "download" ? Text.ElideMiddle : Text.ElideRight }
    Words { id: second; anchors { right: parent.right; rightMargin: 16 } width: Math.min(implicitWidth, 170); height: parent.height; text: root.sub; font { pixelSize: 12; weight: Font.Medium } color: Power.critical && root.cell ? Tint.red : root.weak ? Tint.amber : root.d?.bad ? Tint.w(0.5) : Tint.w(0.62) }
}
