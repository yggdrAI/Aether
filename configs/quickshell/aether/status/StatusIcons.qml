import QtQuick
import Quickshell
import qs.components
import qs.services

// Always in this order and always in the same place: what comes and goes is at the left end.
Row {
    id: root
    property color ink: Theme.wallInk
    readonly property bool onLight: ink.hslLightness < 0.5
    readonly property color ice: Tone.ice(onLight)
    readonly property color faint: Qt.alpha(ink, 0.55) // off

    component Cell: StatusIcon { ink: root.ink; active: root.ice }

    Cell { // only while the screen is being recorded
        visible: Recorder.state === "on"
        icon: Recorder.paused ? "pause" : "circle-dot"; tint: Tone.red(root.onLight); text: Recorder.time; widest: "00:00"
        tip: (Recorder.paused ? "Recording paused" : "Recording the screen") + "\nClick to stop" + (Recorder.capture ? `, right-click to ${Recorder.paused ? "resume" : "pause"}` : "")
        onClicked: { Tips.hide(this); Recorder.stop(); }
        onSecondary: Recorder.pause()
    }
    Cell { // only while the last seconds are being kept
        visible: Recorder.replay !== null
        glyph: Component { Lucide { size: 17; name: "history" } }
        dot: root.ice
        tip: `Instant replay: the last ${Recorder.replay?.secs ?? 0} s are kept in memory\nClick to save them, right-click for settings`
        onClicked: { Tips.hide(this); Recorder.saveReplay(); }
        onSecondary: Recorder.open("record")
    }
    Cell {
        flyout: "mic"; toggles: true
        icon: Audio.micMuted ? "mic-off" : "mic"
        tint: Audio.micMuted ? root.faint : root.ink
        dot: Audio.micUsers.length && !Audio.micMuted ? root.ice : "transparent"
        tip: `Microphone ${!Audio.source ? "not found" : Audio.micMuted ? "muted" : "on"}` + (Audio.source ? `\n${Audio.source.description || Audio.source.name}` : "") + (Audio.micUsers.length ? `\nIn use by ${Audio.micUsers.join(", ")}` : "") + `\nClick to ${Audio.micMuted ? "unmute" : "mute"}, right-click for more`
        onClicked: Audio.toggleMic()
        onScrolled: n => Audio.setMicVolume(Audio.micVolume + n * 0.05)
    }
    Cell {
        flyout: "audio"
        icon: Audio.line; ghost: Audio.line === "volume-x" ? "" : "volume-2"
        tint: Audio.muted ? root.faint : root.ink
        tip: `${Audio.muted ? "Muted" : "Volume " + Math.round(Audio.volume * 100) + "%"}\n${Audio.sink?.description ?? "No output"}\nScroll to adjust, right-click to mute`
        onSecondary: Audio.toggleMute()
        onScrolled: n => Audio.setVolume(Audio.volume + n * 0.05)
    }
    Cell {
        flyout: "wifi"
        readonly property bool lost: !Net.wired && Net.wifiOn && !Net.network
        icon: Net.line; ghost: Net.wired || !Net.network ? "" : "wifi"
        tint: lost ? Tone.amber(root.onLight) : !Net.wired && !Net.wifiOn ? root.faint : root.ink
        tip: Net.summary
    }
    Cell {
        flyout: "bluetooth"
        icon: Net.btLine
        tint: Net.btConnected.length ? root.ice : Net.btOn ? root.ink : root.faint
        tip: Net.btSummary
    }
    Cell {
        visible: Power.present
        flyout: "battery"
        glyph: Component { BatteryGlyph {} }
        text: Power.percent + "%"; widest: "00%"; textFirst: true
        tint: Power.critical ? Tone.red(root.onLight) : Power.low ? Tone.amber(root.onLight) : root.ink
        tip: `${Power.percent}%  ·  ${Power.status}` + (Power.time ? `\n${Power.time}` : "") + (Power.health ? `\nBattery health ${Power.health}` : "")
    }
    Cell {
        flyout: "quick"
        icon: "sliders-horizontal"; lit: open || Ui.controlOpen
        tip: "Quick settings\nRight-click for the Control Center"
        onSecondary: { Tips.hide(this); Ui.openControl(""); }
    }
    Cell {
        icon: Notifs.dnd ? "bell-off" : "bell"; lit: Ui.centerOpen
        tint: Notifs.dnd ? root.faint : root.ink
        dot: Notifs.unread ? root.ice : "transparent"
        tip: (Notifs.unread ? `${Notifs.unread} new notification${Notifs.unread > 1 ? "s" : ""}` : "No new notifications") + (Notifs.dnd ? "\nDo Not Disturb is on" : "\nRight-click for Do Not Disturb")
        onClicked: { Tips.hide(this); Ui.openCenter(""); }
        onSecondary: Notifs.toggleDnd()
    }
    SystemClock { id: time; precision: SystemClock.Minutes }
    Cell {
        flyout: "calendar"
        readonly property bool twelve: Settings.clock === "12" || Settings.clock === "auto" && /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
        tint: root.ink; textSize: 14
        text: Qt.formatTime(time.date, twelve ? "h:mm AP" : "HH:mm"); widest: twelve ? "00:00 AM" : "00:00"
        tip: Qt.formatDate(time.date, "dddd, d MMMM yyyy") + `\nRight-click for ${twelve ? "24" : "12"} hours`
        onSecondary: { Settings.clock = twelve ? "24" : "12"; Settings.save(); }
    }
}
