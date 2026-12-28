import QtQuick
import Quickshell
import qs.components
import qs.services

Overlay {
    id: root
    name: "session"
    property int index: 0
    property int armed: -1 // restart and shut down need a second press
    readonly property var actions: [
        ["lock", "Lock", () => Panels.lock(), Theme.accent],
        ["bedtime", "Sleep", () => Quickshell.execDetached(["systemctl", "suspend"]), Theme.accent],
        ["logout", "Log out", () => Quickshell.execDetached(["uwsm", "stop"]), Theme.accent],
        ["restart_alt", "Restart", () => Quickshell.execDetached(["systemctl", "reboot"]), Theme.accent],
        ["power_settings_new", "Shut down", () => Quickshell.execDetached(["systemctl", "poweroff"]), Theme.red]]
    function run(i: int): void {
        index = i;
        if (i >= 2 && armed !== i) { armed = i; return; }
        Ui.close(); actions[i][2]();
    }
    onOpenChanged: if (open) { index = 0; armed = -1; body.forceActiveFocus(); }
    implicitWidth: 690; implicitHeight: 240
    Glass {
        part: "dialogs"
        id: body
        focus: true
        Keys.onEscapePressed: Ui.close()
        Keys.onLeftPressed: { root.index = (root.index + 4) % 5; root.armed = -1; }
        Keys.onRightPressed: { root.index = (root.index + 1) % 5; root.armed = -1; }
        Keys.onReturnPressed: root.run(root.index)
        anchors.centerIn: parent; width: 604; height: 156
        scale: 1 - 0.06 * root.away; opacity: root.progress
        radius: 26
        Row {
            anchors.centerIn: parent; spacing: 8
            Repeater {
                model: root.actions
                Rectangle {
                    id: b
                    required property var modelData
                    required property int index
                    readonly property bool current: root.index === index
                    readonly property bool sure: root.armed === index
                    width: 108; height: 120; radius: 18
                    color: sure ? modelData[3] : current ? Theme.surfaceActive : Theme.surface
                    border { width: 1; color: current ? Theme.borderBright : Theme.border }
                    Behavior on color { ColorAnimation { duration: Theme.normal } }
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 28; name: b.modelData[0]; size: 30; fill: 1; color: b.sure ? Theme.inverse : b.modelData[3] }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 80; text: b.sure ? "Confirm?" : b.modelData[1]; font.pixelSize: 12; color: b.sure ? Theme.inverse : Theme.textMuted }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: if (root.index !== b.index) { root.index = b.index; root.armed = -1; } onClicked: root.run(b.index) }
                }
            }
        }
    }
}
