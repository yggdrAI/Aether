pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// hyprsunset applies the tint while it runs and restores colour when it exits
Singleton {
    id: root
    readonly property bool active: Settings.night && run.running
    property int tries: 0
    // One left over from a crash would keep its tint and block ours; only this session's is replaced
    function line(): var { return ["sh", "-c", 'for p in $(pgrep -x hyprsunset); do grep -qz "^HYPRLAND_INSTANCE_SIGNATURE=$HYPRLAND_INSTANCE_SIGNATURE$" /proc/$p/environ && kill $p && sleep 0.4; done 2>/dev/null; exec hyprsunset -t "$0"', String(Settings.nightTemperature)]; }
    function toggle(): void { tries = 0; Settings.night = !Settings.night; Settings.save(); }
    function warmth(k: int): void { Settings.nightTemperature = Math.max(2500, Math.min(6000, Math.round(k / 100) * 100)); push.restart(); }
    Timer { id: push; interval: 90; onTriggered: { Settings.save(); if (run.running) { tell.command = ["hyprctl", "hyprsunset", "temperature", String(Settings.nightTemperature)]; tell.running = true; } } }
    Process { id: tell }
    Process {
        id: run
        running: Settings.night && !rest.running
        onStarted: calm.restart()
        Component.onCompleted: command = line()
        onRunningChanged: if (!running) command = line()
        onExited: { calm.stop(); if (!Settings.night) return; if (++root.tries >= 6) { Settings.night = false; Settings.save(); } else rest.start(); } // one from before a restart may still be closing
    }
    Timer { id: rest; interval: 1200 }
    Timer { id: calm; interval: 5000; onTriggered: root.tries = 0 }
}
