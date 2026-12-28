import QtQuick
import qs.services

// What has just started: cover, app, title, artist, and how far it is
Item {
    id: root
    property var d: null
    property bool shown: true
    readonly property var p: Island.player
    readonly property bool timed: (p?.lengthSupported ?? false) && (p?.positionSupported ?? false) && p.length > 0 && p.length < 360000
    readonly property string app: Media.app(p).name
    implicitWidth: Math.round(Math.min(340, Math.max(210, 66 + Math.max(title.implicitWidth, by.implicitWidth) + 52))); implicitHeight: timed ? 62 : 56
    Timer { interval: 1000; repeat: true; running: root.shown && root.timed && Island.playing; onTriggered: root.p.positionChanged() }
    Cover { x: 10; width: 40; height: 40; badge: true; anchors.verticalCenter: parent.verticalCenter }
    Column {
        x: 64; width: root.width - 64 - 48; anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: root.timed ? -4 : 0 } spacing: 1
        Words { id: title; width: parent.width; text: root.p?.trackTitle ?? "" }
        Words { id: by; visible: text !== ""; width: parent.width; text: root.p?.trackArtist || root.app; color: Tint.w(0.58); font { pixelSize: 11; weight: Font.Medium } }
    }
    Track { visible: root.timed; x: 64; y: 44; height: 10; width: root.width - 64 - 20; thin: 2; live: false; ink: Tint.ice; value: root.timed ? root.p.position / root.p.length : 0 }
    Bars { seen: root.shown; tall: 15; anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter; verticalCenterOffset: root.timed ? -5 : 0 } }
}
