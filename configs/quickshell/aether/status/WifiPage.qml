import QtQuick
import Quickshell.Networking
import qs.components
import qs.services
import qs.center
import qs.popup

Column {
    property bool active: false
    spacing: 8
    Head {
        title: Net.wired ? "Ethernet" : Net.network?.name ?? "Wi-Fi"
        detail: Net.wired ? "Connected" : !Net.wifiOn ? "Off" : Net.network ? `Connected  ·  signal ${Math.round(Net.strength * 100)}%` : "Not connected"
        switchable: Net.wifi !== null; on: Net.wifiOn; onToggled: Net.toggleWifi()
    }
    Rule {}
    WifiList { width: parent.width; active: parent.active; line: true }
}
