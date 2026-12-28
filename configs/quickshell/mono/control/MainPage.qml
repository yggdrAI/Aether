import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Networking
import Quickshell.Services.UPower
import qs.components
import qs.services

Column {
    id: root
    property bool active: false
    signal go(string page)
    spacing: 10
    onActiveChanged: Hw.watch(root, active)
    Component.onCompleted: { Hw.watch(root, active); Brightness.refresh(); KeyLight.refresh(); }
    Component.onDestruction: Hw.watch(root, false)

    Grid {
        columns: 2; spacing: 8; width: parent.width
        readonly property real cell: (width - spacing) / 2
        Tile {
            width: parent.cell; icon: Net.icon; title: Net.wired ? "Ethernet" : "Wi-Fi"; on: Net.wifiOn || Net.wired !== null; expandable: true; visible: Net.wifi !== null || Net.wired !== null
            detail: Net.wired ? "Connected" : !Net.wifiOn ? "Off" : Net.network?.name ?? "Not connected"
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled; onExpand: root.go("wifi")
        }
        Tile {
            width: parent.cell; icon: Net.btIcon; title: "Bluetooth"; on: Net.btOn; expandable: true; visible: Net.adapter !== null
            detail: !Net.btOn ? "Off" : Net.btConnected.length > 1 ? Net.btConnected.length + " connected" : Net.btConnected[0]?.name ?? "On"
            onToggled: Net.adapter.enabled = !Net.adapter.enabled; onExpand: root.go("bluetooth")
        }
        Tile { width: parent.cell; icon: Notifs.dnd ? "do_not_disturb_on" : "do_not_disturb_off"; title: "Do Not Disturb"; on: Notifs.dnd; detail: Notifs.dndText; onToggled: Notifs.toggleDnd() }
        Tile { width: parent.cell; icon: "nightlight"; title: "Night light"; on: NightLight.active; expandable: true; detail: NightLight.active ? Settings.nightTemperature + " K" : "Off"; onToggled: NightLight.toggle(); onExpand: root.go("display") }
        Tile { width: parent.cell; icon: "dark_mode"; title: "Dark mode"; on: !Theme.light; expandable: true; detail: Theme.modes.find(m => m[0] === Theme.mode)?.[1] ?? ""; onToggled: Theme.setMode(Theme.light ? "dark" : "light"); onExpand: root.go("look") }
        Tile { width: parent.cell; icon: "vpn_key"; title: "VPN"; on: Vpn.active.length > 0; expandable: true; detail: Vpn.summary; onToggled: if (Vpn.active.length || Vpn.list.length === 1) Vpn.quick(); else root.go("vpn"); onExpand: root.go("vpn") }
        Tile { width: parent.cell; icon: "flight"; title: "Airplane mode"; on: Radio.on; visible: Radio.available; detail: Radio.on ? "All radios off" : "Off"; onToggled: Radio.toggle() }
        Tile { width: parent.cell; icon: Recorder.state === "on" ? "stop_circle" : "screenshot_monitor"; title: Recorder.state === "on" ? "Recording" : "Capture"; tint: Theme.red; on: Recorder.state === "on"; expandable: true; detail: Recorder.state === "on" ? Recorder.time : "Screenshot, record"; onToggled: if (Recorder.state === "on") Recorder.stop(); else root.go("capture"); onExpand: root.go("capture") }
    }

    component More: BarButton { property string page; keys: true; width: 30; anchors.verticalCenter: parent.verticalCenter; onClicked: root.go(page); Icon { name: "chevron_right"; size: 18; height: 28; color: Theme.textMuted } }
    Column {
        width: parent.width; spacing: 8
        Row { width: parent.width; spacing: 6; Slider { width: parent.width - 36; icon: Audio.icon; value: Audio.volume; dimmed: Audio.muted; onMoved: v => Audio.setVolume(v); onIconClicked: Audio.toggleMute() } More { page: "audio" } }
        Row { width: parent.width; spacing: 6; visible: Audio.source !== null; Slider { width: parent.width - 36; icon: Audio.micMuted ? "mic_off" : "mic"; value: Audio.micVolume; dimmed: Audio.micMuted; onMoved: v => Audio.setMicVolume(v); onIconClicked: Audio.toggleMic() } More { page: "audio" } }
        Row { width: parent.width; spacing: 6; visible: Brightness.available; Slider { width: parent.width - 36; icon: "brightness_6"; value: Brightness.value; onMoved: v => Brightness.set(v) } More { page: "display" } }
        Slider { width: parent.width - 36; visible: KeyLight.available; icon: "keyboard"; value: KeyLight.value; onMoved: v => KeyLight.set(v); onIconClicked: KeyLight.set(KeyLight.value > 0 ? 0 : 1) }
    }

    Rectangle {
        width: parent.width; height: Power.present ? 92 : 50; radius: Theme.radius; color: Theme.surface; border { width: 1; color: Theme.border }
        Item {
            visible: Power.present; width: parent.width; height: 48
            Icon { x: 14; height: parent.height; size: 20; fill: 1; color: Power.low ? Theme.red : Theme.text; name: Power.icon }
            Label { x: 42; height: parent.height; text: Power.percent + "%"; font { pixelSize: 15; weight: Font.DemiBold } }
            Label { anchors { right: parent.right; rightMargin: 14 } height: parent.height; text: Power.status + (Power.time ? "  ·  " + Power.time : ""); font.pixelSize: 11; color: Theme.textMuted }
        }
        Segments {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
            options: [[PowerProfile.PowerSaver, "Saver", "energy_savings_leaf"], [PowerProfile.Balanced, "Balanced", "balance"], ...(PowerProfiles.hasPerformanceProfile ? [[PowerProfile.Performance, "Performance", "bolt"]] : [])]
            value: PowerProfiles.profile; onChosen: v => PowerProfiles.profile = v
        }
    }

    Rectangle {
        width: parent.width; height: 64; radius: Theme.radius; color: Theme.surface; border { width: 1; color: Theme.border }
        visible: Media.player !== null
        ClippingRectangle {
            x: 10; y: 10; width: 44; height: 44; radius: 10; color: Theme.surfaceHover
            Icon { anchors.centerIn: parent; name: "music_note"; color: Theme.textFaint }
            Image { anchors.fill: parent; source: Media.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(88, 88); asynchronous: true }
        }
        Column {
            x: 64; width: parent.width - 180; anchors.verticalCenter: parent.verticalCenter
            Label { width: parent.width; text: Media.player?.trackTitle || Media.player?.identity || ""; font { pixelSize: 12; weight: Font.DemiBold } textFormat: Text.PlainText }
            Label { width: parent.width; text: Media.player?.trackArtist ?? ""; font.pixelSize: 11; color: Theme.textMuted; textFormat: Text.PlainText }
        }
        Row {
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            BarButton { keys: true; onClicked: Media.previous(); Icon { name: "skip_previous"; fill: 1; height: 28 } }
            BarButton { keys: true; onClicked: Media.toggle(); Icon { name: Media.player?.isPlaying ? "pause" : "play_arrow"; fill: 1; size: 20; height: 28 } }
            BarButton { keys: true; onClicked: Media.next(); Icon { name: "skip_next"; fill: 1; height: 28 } }
        }
    }

    Column {
        width: parent.width; spacing: 8
        Row {
            id: gauges
            spacing: 8; readonly property real cell: (root.width - 24) / 4
            function deg(t: var): string { return t === null || t === undefined ? "" : Math.round(t) + " °C"; }
            Gauge { width: gauges.cell; title: "CPU"; value: Hw.cpu; below: gauges.deg(Hw.cpuTemp) }
            Gauge { width: gauges.cell; title: Hw.rtx ? "RTX" : "Radeon"; value: Hw.rtx ? Hw.gpu : Hw.igpu; below: gauges.deg(Hw.rtx ? Hw.gpuTemp : Hw.igpuTemp) }
            Gauge { width: gauges.cell; title: "RAM"; value: Hw.ram; below: Hw.ramUsed === null ? "" : Hw.ramUsed.toFixed(1) + " GB" }
            Gauge { width: gauges.cell; title: "VRAM"; value: Hw.vram; off: "asleep"; below: Hw.vramUsed === null ? "" : Hw.vramUsed.toFixed(1) + " GB" }
        }
        Rectangle {
            width: parent.width; height: 40; radius: Theme.radius; color: Theme.surface; border { width: 1; color: Theme.border }
            Row { x: 14; height: parent.height; spacing: 6; Icon { name: "arrow_downward"; size: 15; height: 40; color: Theme.textMuted } Label { width: 78; height: 40; font.pixelSize: 12; text: Hw.rate(Hw.down) } Icon { name: "arrow_upward"; size: 15; height: 40; color: Theme.textMuted } Label { width: 78; height: 40; font.pixelSize: 12; text: Hw.rate(Hw.up) } }
            BarButton { keys: true; anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } onClicked: { Ui.close(); Panels.hardware(); } Label { text: "Hardware"; height: 28; font.pixelSize: 11; color: Theme.textMuted } Icon { name: "chevron_right"; size: 16; height: 28; color: Theme.textMuted } }
        }
    }
}
