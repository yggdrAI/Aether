pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.components

Singleton {
    readonly property var dev: UPower.displayDevice
    readonly property var cell: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
    readonly property bool present: dev?.isPresent ?? false
    readonly property int percent: Math.round((dev?.percentage ?? 0) * 100)
    readonly property bool plugged: !UPower.onBattery
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging
    readonly property bool low: present && !plugged && percent <= 20
    readonly property bool critical: low && percent <= 10
    readonly property string health: cell?.healthSupported ? Math.round(cell.healthPercentage) + "%" : ""
    readonly property color tint: plugged ? Theme.accent : percent <= 20 ? Theme.red : Theme.text
    readonly property string icon: {
        if (plugged) return "battery_charging_full";
        const n = Math.round(percent / 100 * 7);
        return n >= 7 ? "battery_full" : `battery_${n}_bar`;
    }
    readonly property string status: charging ? "Charging" : !plugged ? "On battery" : percent >= 99 ? "Fully charged" : "Plugged in"
    readonly property string time: charging && dev.timeToFull > 0 ? `Full in ${span(dev.timeToFull)}` : !plugged && dev.timeToEmpty > 0 ? `${span(dev.timeToEmpty)} left` : ""
    function span(s: real): string { const m = Math.round(s / 60); return m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} min` : `${m} min`; }
}
