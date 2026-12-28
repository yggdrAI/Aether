import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Networking
import qs.components

// Battery, Wi-Fi and weather, small and in a corner
Row {
    id: root
    property color ink
    readonly property var c: Look.c.info
    readonly property var dev: UPower.displayDevice
    readonly property int percent: Math.round((dev?.percentage ?? 0) * 100)
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi)?.networks.values.find(n => n.connected) ?? null
    readonly property var sky: Look.ready.weather ?? null
    spacing: 18
    component Bit: Row {
        property string icon
        property string text
        spacing: 6
        Icon { name: parent.icon; size: 18; fill: 1; height: 22; color: root.ink }
        Label { text: parent.text; visible: text !== ""; height: 22; color: root.ink; font.pixelSize: 13 }
    }
    Bit { visible: root.c.weather && root.sky !== null; icon: root.sky?.icon ?? ""; text: root.sky ? `${Math.round(root.sky.t)}°` : "" }
    Bit { visible: root.c.wifi; icon: root.wifi ? "wifi" : "wifi_off"; text: root.wifi?.name ?? "" }
    Bit {
        visible: root.c.battery && (root.dev?.isPresent ?? false)
        icon: !UPower.onBattery ? "battery_charging_full" : root.percent >= 93 ? "battery_full" : `battery_${Math.min(6, Math.round(root.percent / 100 * 7))}_bar`
        text: root.percent + "%" + (root.dev?.state === UPowerDeviceState.Charging ? "  Charging" : "")
    }
}
