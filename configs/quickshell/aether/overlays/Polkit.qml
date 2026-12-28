import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.components

// Administrator password prompt
Scope {
    PolkitAgent { id: agent; path: "/org/aether/PolkitAgent" }
    readonly property bool registered: agent.isRegistered
    PanelWindow {
        id: root
        readonly property var flow: agent.flow
        readonly property bool open: agent.isActive
        property string message: ""
        onOpenChanged: if (open) { input.text = ""; input.forceActiveFocus(); }
        onFlowChanged: { input.text = ""; if (flow?.message) message = flow.message; }
        visible: open || card.opacity > 0.01
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "aether-auth"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.28); opacity: card.opacity }
        MouseArea { anchors.fill: parent }
        Glass {
            part: "dialogs"
            id: card
            anchors.centerIn: parent; width: 400; height: col.implicitHeight + 48
            radius: 26
            opacity: root.open ? 1 : 0; scale: root.open ? 1 : 0.95
            Behavior on opacity { NumberAnimation { duration: Theme.normal } }
            Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
            Column {
                id: col
                x: 24; y: 24; width: 352; spacing: 12
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "shield_lock"; size: 34; fill: 1 }
                Label { width: parent.width; text: "Authentication required"; horizontalAlignment: Text.AlignHCenter; font { pixelSize: 16; weight: Font.DemiBold } }
                Label { width: parent.width; text: root.message; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 5; horizontalAlignment: Text.AlignHCenter; color: Theme.textMuted; font.pixelSize: 12 }
                Rectangle {
                    width: parent.width; height: 42; radius: Theme.radius; color: Theme.surface
                    border { width: 1; color: input.activeFocus ? Theme.borderBright : Theme.border }
                    Label { x: 14; height: 42; text: "Password"; visible: !input.text; color: Theme.textFaint }
                    TextInput {
                        id: input
                        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                        color: Theme.text; font { family: Theme.font; pixelSize: 14 }
                        onAccepted: { root.flow?.submit(text); text = ""; }
                        Keys.onEscapePressed: root.flow?.cancelAuthenticationRequest()
                    }
                }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12; visible: text !== ""; text: root.flow?.supplementaryMessage || (root.flow?.failed ? "That didn't work. Try again." : "") }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                    PillButton { text: "Cancel"; implicitWidth: 120; implicitHeight: 34; onClicked: root.flow?.cancelAuthenticationRequest() }
                    PillButton { text: "Authenticate"; primary: true; implicitWidth: 120; implicitHeight: 34; onClicked: input.accepted() }
                }
            }
        }
    }
}
