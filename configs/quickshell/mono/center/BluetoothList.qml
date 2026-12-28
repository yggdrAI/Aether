import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.components
import qs.services

Column {
    id: root
    property bool active: false
    property bool find: active   // look for new devices
    property bool line: false    // icons in the style of the status menus
    readonly property var devices: Bluetooth.devices.values.filter(d => d.deviceName || d.paired)
        .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name)).slice(0, 7)
    spacing: 2
    Binding { target: Net.adapter; property: "discovering"; value: root.find && root.active && Net.btOn; when: Net.adapter !== null && Net.btOn }
    Label { visible: !root.devices.length; width: parent.width; height: 40; horizontalAlignment: Text.AlignHCenter; text: Net.btOn ? (root.find ? "Searching for devices" : "No paired devices") : "Bluetooth is off"; color: Theme.textFaint; font.pixelSize: 12 }
    Repeater {
        model: ScriptModel { values: root.devices; objectProp: "address" }
        Rectangle {
            id: row
            required property var modelData
            width: root.width; height: 40; radius: 12
            color: area.containsMouse ? Theme.surfaceHover : "transparent"
            activeFocusOnTab: true
            Keys.onSpacePressed: area.clicked(null)
            Keys.onReturnPressed: area.clicked(null)
            Ring {}
            MouseArea {
                id: area
                anchors.fill: parent; hoverEnabled: true
                onClicked: { const d = row.modelData; if (d.connected) d.disconnect(); else if (d.paired) d.connect(); else { d.trusted = true; d.pair(); } }
            }
            Badge { x: root.line ? 2 : 6; y: 6; line: !root.line ? "" : /head|audio/.test(row.modelData.icon) ? "headphones" : /phone/.test(row.modelData.icon) ? "smartphone" : /mouse/.test(row.modelData.icon) ? "mouse" : /keyboard/.test(row.modelData.icon) ? "keyboard" : /gaming/.test(row.modelData.icon) ? "gamepad-2" : "bluetooth"; on: row.modelData.connected; icon: /head|audio/.test(row.modelData.icon) ? "headphones" : /phone/.test(row.modelData.icon) ? "smartphone" : /mouse/.test(row.modelData.icon) ? "mouse" : /keyboard/.test(row.modelData.icon) ? "keyboard" : /gaming/.test(row.modelData.icon) ? "sports_esports" : "bluetooth" }
            Label { x: root.line ? 34 : 44; width: parent.width - 150; height: 40; text: row.modelData.name; font.pixelSize: 12; textFormat: Text.PlainText }
            Label {
                anchors { right: parent.right; rightMargin: 10 } height: 40; font.pixelSize: 11; color: Theme.textFaint
                text: row.modelData.pairing ? "Pairing…" : row.modelData.state === BluetoothDeviceState.Connecting ? "Connecting…" : row.modelData.connected ? (area.containsMouse ? "Disconnect" : row.modelData.batteryAvailable ? Math.round(row.modelData.battery * 100) + "%" : "Connected") : row.modelData.paired ? "Paired" : "Pair"
            }
        }
    }
}
