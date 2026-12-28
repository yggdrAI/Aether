pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth

Singleton {
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property real strength: network?.signalStrength ?? 0
    readonly property string icon: wired ? "lan" : !wifiOn ? "signal_wifi_off" : !network ? "signal_wifi_bad" : wedge(strength)
    function toggleWifi(): void { Networking.wifiEnabled = !Networking.wifiEnabled; }
    // Solid fan, filled to the signal level
    function wedge(s: real): string { return s > 0.7 ? "signal_wifi_4_bar" : s > 0.5 ? "network_wifi_3_bar" : s > 0.3 ? "network_wifi_2_bar" : s > 0.1 ? "network_wifi_1_bar" : "signal_wifi_0_bar"; }
    // Lucide's: a connection shows at least one arc, so that it differs from none
    function arcs(s: real): string { return s > 0.66 ? "wifi" : s > 0.33 ? "wifi-high" : "wifi-low"; }
    readonly property string line: wired ? "ethernet-port" : !wifiOn ? "wifi-off" : network ? arcs(strength) : "wifi-zero"
    readonly property string btLine: !btOn ? "bluetooth-off" : btConnected.length ? "bluetooth-connected" : "bluetooth"
    readonly property string summary: wired ? "Ethernet connected" : !wifiOn ? "Wi-Fi off" : network ? `${network.name}  ·  ${Math.round(strength * 100)}%` : "Not connected"

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: adapter?.enabled ?? false
    readonly property var btConnected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property string btIcon: !btOn ? "bluetooth_disabled" : btConnected.length ? "bluetooth_connected" : "bluetooth"
    readonly property string btSummary: !btOn ? "Bluetooth off" : btConnected.length
        ? btConnected.map(d => d.name + (d.batteryAvailable ? `  ·  ${Math.round(d.battery * 100)}%` : "")).join("\n") : "Bluetooth on, nothing connected"
}
