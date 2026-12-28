import QtQuick
import Quickshell
import qs.components
import qs.services

// Music, opened: cover, words, position and the buttons; the volume, and another player if there is one
Item {
    id: root
    property var d: null
    property bool shown: true
    readonly property var p: Island.player
    readonly property bool timed: (p?.lengthSupported ?? false) && (p?.positionSupported ?? false) && p.length > 0 && p.length < 360000
    readonly property var app: Media.app(p)
    property bool loud: false // the buttons make room for the volume
    onShownChanged: if (!shown) loud = false
    readonly property var after: { const l = Media.players, i = l.indexOf(p); return l.length > 1 ? l[(i + 1) % l.length] : null; }
    implicitWidth: 372; implicitHeight: 16 + 76 + (timed ? 46 : 8) + 40 + 10
    // Players do not announce their position; it is worked out once a second, only while this can be seen
    Timer { interval: 1000; repeat: true; running: root.shown && root.timed && root.p.isPlaying; onTriggered: root.p.positionChanged() }
    Cover { id: cover; x: 16; y: 16; width: 76; height: 76 }
    Column {
        x: 108; width: root.width - 108 - 60; anchors.verticalCenter: cover.verticalCenter; spacing: 3
        Row { spacing: 6; visible: root.app.name !== ""; AppIcon { visible: root.app.icon !== ""; implicitSize: 13; icon: root.app.icon; anchors.verticalCenter: parent.verticalCenter } Words { text: root.app.name; color: Tint.w(0.5); font { pixelSize: 11; weight: Font.Medium } } }
        Words { width: parent.width; text: root.p?.trackTitle || "Nothing is playing"; font.pixelSize: 15 }
        Words { visible: text !== ""; width: parent.width; text: root.p?.trackArtist ?? ""; color: Tint.w(0.62); font { pixelSize: 13; weight: Font.Medium } }
    }
    Bars { seen: root.shown; tall: 20; anchors { right: parent.right; rightMargin: 24; verticalCenter: cover.verticalCenter } }
    Item {
        visible: root.timed; x: 20; y: 102; width: root.width - 40; height: 32
        Track { id: line; width: parent.width; thin: 4; ink: Tint.ice; late: true; live: root.p?.canSeek ?? false; value: root.timed ? root.p.position / root.p.length : 0; onMoved: v => { root.p.position = v * root.p.length; } }
        Words { y: 18; text: Tint.span(line.held ? line.drag * root.p.length : root.p?.position ?? 0); color: Tint.w(0.5); font { pixelSize: 11; weight: Font.Medium } }
        Words { y: 18; anchors.right: parent.right; text: root.timed ? Tint.span(root.p.length) : ""; color: Tint.w(0.5); font { pixelSize: 11; weight: Font.Medium } }
    }
    Key { // another program with something to play: on to that one
        visible: root.after !== null && !root.loud; anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 10 }
        onClicked: Media.chosen = root.after
        AppIcon { anchors.centerIn: parent; implicitSize: 18; opacity: 0.75; icon: Media.app(root.after).icon || "audio-x-generic" }
    }
    Row {
        enabled: !root.loud; opacity: root.loud ? 0 : 1; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
        spacing: 12
        Key { icon: "skip-back"; size: 19; enabled: root.p?.canGoPrevious ?? false; onClicked: Media.previous() }
        Key { icon: Island.playing ? "pause" : "play"; size: 24; enabled: root.p?.canTogglePlaying ?? false; onClicked: Media.toggle() }
        Key { icon: "skip-forward"; size: 19; enabled: root.p?.canGoNext ?? false; onClicked: Media.next() }
    }
    Item {
        enabled: root.loud; opacity: root.loud ? 1 : 0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
        anchors { left: parent.left; leftMargin: 24; right: speaker.left; rightMargin: 10; bottom: parent.bottom; bottomMargin: 10 } height: 40
        Words { id: much; width: 34; height: parent.height; text: Audio.muted ? "Off" : Math.round(Audio.volume * 100); font.pixelSize: 12; color: Tint.w(0.62) }
        Track { x: 38; width: parent.width - 38; anchors.verticalCenter: parent.verticalCenter; ink: Tint.ice; thin: 4; dim: Audio.muted; value: Audio.volume; onMoved: v => { if (Audio.muted && v > 0) Audio.toggleMute(); Audio.setVolume(v); } }
    }
    Key { // the volume: turn the wheel on it, or click for the slider
        id: speaker
        anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 10 }
        icon: Audio.line; size: 17; plain: !root.loud; ink: Audio.muted ? Tint.red : Tint.w(0.8)
        onClicked: root.loud = !root.loud
        WheelHandler { onWheel: e => { root.loud = true; Audio.setVolume(Audio.volume + Math.sign(e.angleDelta.y) * 0.04); } }
    }
}
