pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

// Airplane mode: every radio the laptop has is off. Leaving it brings back only what was on before.
Singleton {
    readonly property bool available: Net.wifi !== null || Net.adapter !== null
    readonly property bool on: available && !Net.wifiOn && !Net.btOn
    function toggle(): void {
        if (!on) {
            Settings.radios = (Net.wifiOn ? "w" : "") + (Net.btOn ? "b" : ""); Settings.save();
            Networking.wifiEnabled = false; if (Net.adapter) Net.adapter.enabled = false;
        } else {
            const was = Settings.radios || "w";
            if (was.includes("w")) Networking.wifiEnabled = true;
            if (was.includes("b") && Net.adapter) Net.adapter.enabled = true;
        }
    }
}
