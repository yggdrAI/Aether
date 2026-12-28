import QtQuick
import Quickshell
import Quickshell.Networking
import qs.components
import qs.services

Column {
    id: root
    property bool active: false
    property bool line: false    // icons in the style of the status menus
    property string asking: ""   // network waiting for a password
    property string failed: ""
    readonly property var networks: (Net.wifi?.networks.values ?? []).filter(n => n.name)
        .sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)).slice(0, 7)
    spacing: 2
    onActiveChanged: { asking = ""; failed = ""; }
    Binding { target: Net.wifi; property: "scannerEnabled"; value: root.active && Net.wifiOn; when: Net.wifi !== null }

    Label { visible: !root.networks.length; width: parent.width; height: 40; horizontalAlignment: Text.AlignHCenter; text: Net.wifiOn ? "Searching for networks" : "Wi-Fi is off"; color: Theme.textFaint; font.pixelSize: 12 }
    Repeater {
        model: ScriptModel { values: root.networks; objectProp: "name" }
        Rectangle {
            id: row
            required property var modelData
            readonly property bool asks: root.asking === modelData.name
            readonly property bool open: modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe
            width: root.width; height: asks ? 82 : 40; radius: 12
            color: area.containsMouse || asks ? Theme.surfaceHover : "transparent"
            Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            Connections { target: row.modelData; function onConnectionFailed() { root.failed = row.modelData.name; if (!row.open) root.asking = row.modelData.name; } }
            activeFocusOnTab: true
            Keys.onSpacePressed: area.clicked(null)
            Keys.onReturnPressed: area.clicked(null)
            Ring {}
            MouseArea {
                id: area
                anchors.fill: parent; hoverEnabled: true
                onClicked: {
                    const n = row.modelData; root.failed = "";
                    if (n.connected) n.disconnect();
                    else if (n.known || row.open) n.connect();
                    else { root.asking = row.asks ? "" : n.name; if (root.asking) pass.forceActiveFocus(); }
                }
            }
            Badge { x: root.line ? 2 : 6; y: 6; line: root.line ? Net.arcs(row.modelData.signalStrength) : ""; icon: Net.wedge(row.modelData.signalStrength); on: row.modelData.connected }
            Label { x: root.line ? 34 : 44; width: parent.width - 150; height: 40; text: row.modelData.name; font.pixelSize: 12; textFormat: Text.PlainText }
            Label {
                anchors { right: parent.right; rightMargin: 10 } height: 40; font.pixelSize: 11; color: Theme.textFaint
                text: root.failed === row.modelData.name ? "Couldn't connect" : row.modelData.stateChanging ? "Working…" : row.modelData.connected ? (area.containsMouse ? "Disconnect" : "Connected") : row.modelData.known ? "Saved" : row.open ? "Open" : ""
            }
            Rectangle {
                visible: row.asks; x: 8; y: 43; width: parent.width - 16; height: 32; radius: 10; color: Theme.surface
                border { width: 1; color: Theme.borderBright }
                Label { x: 10; height: 32; text: "Password, then Enter"; visible: !pass.text; color: Theme.textFaint; font.pixelSize: 12 }
                TextInput {
                    id: pass
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter; echoMode: TextInput.Password; clip: true
                    color: Theme.text; font { family: Theme.font; pixelSize: 12 }
                    onAccepted: if (text.length >= 8) { row.modelData.connectWithPsk(text); text = ""; root.asking = ""; }
                    Keys.onEscapePressed: { text = ""; root.asking = ""; }
                }
            }
        }
    }
}
