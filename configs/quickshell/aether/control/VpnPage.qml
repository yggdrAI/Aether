import QtQuick
import Quickshell
import qs.components
import qs.services

Column {
    id: root
    property bool active: false
    spacing: 4
    Binding { target: Vpn; property: "watching"; value: root.active }
    Label { visible: !Vpn.list.length; width: parent.width; wrapMode: Text.Wrap; leftPadding: 4; bottomPadding: 8; font.pixelSize: 12; color: Theme.textMuted; text: "No VPN is set up yet. Your provider can give you a WireGuard (.conf) or OpenVPN (.ovpn) file." }
    Repeater {
        model: ScriptModel { values: Vpn.list; objectProp: "uuid" }
        Line {
            required property var modelData
            readonly property var v: Vpn.list.find(x => x.uuid === modelData.uuid) ?? modelData
            icon: "vpn_key"; title: v.name; on: v.on; detail: v.type === "wireguard" ? "WireGuard" : "VPN"
            word: Vpn.busy === v.uuid ? "Working…" : v.on ? "Connected" : "Connect"; onClicked: Vpn.toggle(v)
        }
    }
    PillButton { text: Vpn.busy === "import" ? "Adding…" : "Add from a file…"; onClicked: { Ui.close(); Vpn.add(); } }
}
