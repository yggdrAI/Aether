import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.components

// Hands the motion settings on: Hyprland reads the file again when it changes, and when the charger is
// plugged in or pulled out. The settings themselves are in components/Theme.qml.
Scope {
    id: root
    readonly property bool battery: UPower.onBattery
    readonly property string now: Theme.motionText + battery
    property string told: ""
    onBatteryChanged: Theme.onBattery = battery
    onNowChanged: soon.restart()
    Component.onCompleted: { Theme.onBattery = battery; told = now; } // Hyprland read the file at its own start
    Timer { id: soon; interval: 60; onTriggered: if (root.told !== root.now) { root.told = root.now; Hyprland.dispatch("function() if AetherMotion then AetherMotion.load() end end"); } }
}
