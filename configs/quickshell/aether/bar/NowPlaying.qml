import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

// What is playing, whichever app it comes from. The buttons appear under the pointer. Aether Sonora's settings can switch it off.
Item {
    id: root
    property color ink: Theme.wallInk
    property real room: 420 // the most it may take
    readonly property bool onLight: ink.hslLightness < 0.5
    readonly property var p: Media.player
    readonly property bool playing: p?.isPlaying ?? false
    property bool here: true // this copy is the one to show
    property bool wanted: false
    property bool stale: false // paused for ten minutes: the bar gets its room back
    onPlayingChanged: if (playing) stale = false
    Timer { running: !root.playing && root.p !== null; interval: 600000; onTriggered: root.stale = true }
    readonly property bool on: here && wanted && !stale && (p?.trackTitle ?? "") !== ""
    readonly property var app: Media.app(p)
    readonly property bool open: Ui.panel === "flyout" && Ui.flyout === "media"
    readonly property bool hovered: hover.hovered
    implicitHeight: 32; implicitWidth: on ? body.width : 0
    visible: opacity > 0.01; opacity: on ? 1 : 0; clip: true
    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    Behavior on implicitWidth { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    function run(what: string): void { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/aether-sonora", what]); }
    readonly property bool tipWanted: hovered && Ui.panel === ""
    readonly property string tip: `${p?.trackTitle ?? ""}\n${[p?.trackArtist, app.name].filter(x => x).join("  ·  ")}\nRight-click to ${playing ? "pause" : "play"}, scroll to skip`
    onTipWantedChanged: tipWanted ? Tips.show(root, tip) : Tips.hide(root)
    onTipChanged: if (tipWanted) Tips.show(root, tip)
    Component.onDestruction: Tips.hide(root)
    FileView { path: Quickshell.env("HOME") + "/.config/aether-sonora/config.json"; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: try { root.wanted = JSON.parse(text()).bar !== false; } catch (e) {} }
    // The title that is shown; a new one fades in
    property string title: ""
    readonly property string fresh: p?.trackTitle ?? ""
    onFreshChanged: if (!fresh) return; else if (!title || !on) title = fresh; else swap.restart()
    Component.onCompleted: title = fresh
    SequentialAnimation {
        id: swap
        NumberAnimation { target: words; property: "opacity"; to: 0; duration: Theme.ms(90) }
        ScriptAction { script: root.title = root.fresh }
        NumberAnimation { target: words; property: "opacity"; to: 1; duration: Theme.ms(150) }
    }
    HoverHandler { id: hover }

    Item {
        id: body
        height: 32; width: 9 + icon.width + 8 + words.width + (keys.visible ? 6 + keys.width : 0) + 7
        Behavior on width { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
        Rectangle {
            anchors { fill: parent; topMargin: 3; bottomMargin: 3 }
            radius: 8; color: Qt.alpha(root.ink, m.pressed ? 0.17 : root.open ? 0.12 : root.hovered ? 0.09 : 0)
            Behavior on color { ColorAnimation { duration: Theme.fast } }
        }
        Item { // the app it comes from, in grey until pointed at
            id: icon
            x: 9; width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
            AppIcon {
                id: appIcon
                visible: root.app.icon !== ""; anchors.fill: parent; icon: root.app.icon; opacity: root.playing || root.hovered ? 1 : 0.6
                layer.enabled: true; layer.smooth: true
                layer.effect: MultiEffect { saturation: root.hovered || root.open ? 0 : -1; brightness: root.hovered || root.open ? 0 : 0.12; Behavior on saturation { NumberAnimation { duration: Theme.fast } } }
            }
            Solid { visible: !appIcon.visible; anchors.fill: parent; name: "music"; color: Qt.alpha(root.ink, 0.84) }
        }
        Row {
            id: words
            x: 33; height: 32; spacing: 8
            readonly property real most: root.room - 40 - (name.visible ? name.width + spacing : 0)
            Label { height: 32; width: Math.min(implicitWidth, words.most); text: root.title; textFormat: Text.PlainText; color: root.ink; font { pixelSize: 12; weight: Font.DemiBold } opacity: root.playing || root.hovered ? 0.96 : 0.66; Behavior on opacity { NumberAnimation { duration: Theme.normal } } }
            Label { id: name; visible: text !== ""; height: 32; width: Math.min(implicitWidth, 110); text: root.app.name; textFormat: Text.PlainText; color: Qt.alpha(root.ink, 0.5); font.pixelSize: 12 }
            Rectangle { visible: root.playing; width: 5; height: 5; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: Tone.ice(root.onLight) }
        }
        MouseArea {
            id: m
            property real wheel: 0
            anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: e => {
                if (e.button === Qt.RightButton) return Media.toggle();
                if (e.button === Qt.MiddleButton) return root.run("open");
                Tips.hide(root); Ui.toggleFlyout("media", root.mapToItem(null, 0, 0).x + 12 + 24);
            }
            onWheel: e => { wheel += e.angleDelta.y; if (Math.abs(wheel) >= 120) { if (wheel < 0) Media.next(); else Media.previous(); wheel = 0; } }
        }
        Row {
            id: keys
            x: words.x + words.width + 6; anchors.verticalCenter: parent.verticalCenter
            visible: opacity > 0.01; opacity: root.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            component Key: Item {
                id: key
                property string icon
                signal clicked()
                width: 24; height: 26; opacity: enabled ? 1 : 0.3
                Solid { anchors.centerIn: parent; size: 15; name: key.icon; color: Qt.alpha(root.ink, touch.containsMouse ? 1 : 0.8); soft: true }
                MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; onClicked: key.clicked() }
            }
            Key { icon: "skip-back"; enabled: root.p?.canGoPrevious ?? false; onClicked: Media.previous() }
            Key { icon: root.playing ? "pause" : "play"; enabled: root.p?.canTogglePlaying ?? false; onClicked: Media.toggle() }
            Key { icon: "skip-forward"; enabled: root.p?.canGoNext ?? false; onClicked: Media.next() }
        }
    }
}
