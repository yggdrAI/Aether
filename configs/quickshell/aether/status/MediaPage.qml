import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services
import qs.popup

// What is playing: cover, words, position, buttons, and the other players if there are any
Column {
    id: root
    property bool active: false
    readonly property var p: Media.player
    readonly property var app: Media.app(p)
    readonly property bool timed: (p?.lengthSupported ?? false) && (p?.positionSupported ?? false) && p.length > 0 && p.length < 360000
    function span(s: real): string { const n = Math.max(0, Math.floor(s)), h = Math.floor(n / 3600), m = Math.floor(n / 60) % 60; return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(n % 60).padStart(2, "0"); }
    function sonora(what: string): void { Ui.close(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/sonora", what]); }
    spacing: 10
    // Players do not announce their position; it is worked out once a second, only while this can be seen
    Timer { interval: 1000; repeat: true; running: root.active && root.timed && root.p.isPlaying; onTriggered: root.p.positionChanged() }

    Label { visible: !root.p; x: 4; height: 30; text: "Nothing is playing"; font.pixelSize: 12; color: Theme.textFaint }
    Item {
        visible: root.p !== null; width: parent.width; height: Math.max(60, says.implicitHeight)
        ClippingRectangle {
            x: 2; width: 60; height: 60; radius: 10; color: Theme.ink(0.08)
            AppIcon { visible: root.app.icon !== ""; anchors.centerIn: parent; implicitSize: 28; icon: root.app.icon; opacity: 0.8 }
            Lucide { visible: root.app.icon === ""; anchors.centerIn: parent; size: 22; name: "music"; color: Theme.textFaint }
            Image { anchors.fill: parent; source: root.p?.trackArtUrl ?? ""; sourceSize: Qt.size(120, 120); fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
        Column {
            id: says
            x: 74; width: parent.width - 78; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Label { width: parent.width; text: root.p?.trackTitle ?? ""; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; font { pixelSize: 13; weight: Font.DemiBold } }
            Label { width: parent.width; visible: text !== ""; text: [root.p?.trackArtist, root.p?.trackAlbum].filter(x => x).join("  ·  "); textFormat: Text.PlainText; font.pixelSize: 11; color: Theme.textMuted }
            Label { width: parent.width; text: root.app.name + (root.p?.isPlaying ? "" : "  ·  paused"); textFormat: Text.PlainText; font.pixelSize: 11; color: Theme.textFaint }
        }
    }
    Item {
        visible: root.timed; width: parent.width; height: 32
        Fader {
            id: seek
            x: 4; width: parent.width - 8; label: "Position"; tint: Tone.on; enabled: root.p?.canSeek ?? false
            value: root.timed ? root.p.position / root.p.length : 0
            onDropped: v => root.p.position = v * root.p.length
        }
        Label { x: 4; y: 17; height: 14; font.pixelSize: 10; color: Theme.textFaint; text: root.timed ? root.span(seek.level * root.p.length) : "" }
        Label { anchors { right: parent.right; rightMargin: 4 } y: 17; height: 14; font.pixelSize: 10; color: Theme.textFaint; text: root.timed ? root.span(root.p.length) : "" }
    }
    Row {
        visible: root.p !== null; anchors.horizontalCenter: parent.horizontalCenter; spacing: 14
        Tap { width: 34; height: 34; radius: 17; size: 16; icon: "skip-back"; label: "Previous"; enabled: root.p?.canGoPrevious ?? false; onClicked: Media.previous() }
        Tap { width: 34; height: 34; radius: 17; size: 18; tint: Theme.text; icon: root.p?.isPlaying ? "pause" : "play"; label: root.p?.isPlaying ? "Pause" : "Play"; enabled: root.p?.canTogglePlaying ?? false; onClicked: Media.toggle() }
        Tap { width: 34; height: 34; radius: 17; size: 16; icon: "skip-forward"; label: "Next"; enabled: root.p?.canGoNext ?? false; onClicked: Media.next() }
    }
    Rule {}
    Column {
        visible: Media.players.length > 1; width: parent.width; spacing: 1
        Caption { text: "Players" }
        Repeater {
            model: ScriptModel { values: Media.players }
            Pick {
                required property var modelData
                readonly property var app: Media.app(modelData)
                picture: app.icon; icon: app.icon ? "" : "music"; title: modelData.trackTitle; on: modelData === Media.player
                word: modelData.isPlaying ? "Playing" : ""; onClicked: Media.chosen = modelData
            }
        }
        Item { width: 1; height: 8 }
        Rule {}
    }
    Column {
        width: parent.width; spacing: 1
        Pick { visible: root.p?.canRaise ?? false; icon: "arrow-up-right"; title: "Show " + root.app.name; onClicked: { root.p.raise(); Ui.close(); } }
        Pick { icon: "music"; title: "Mini player"; onClicked: root.sonora("mini") }
    }
}
