import QtQuick
import QtMultimedia

// A video, always without sound. If it cannot be played the still picture stays.
Item {
    id: root
    property string file
    property real speed: 1
    property bool hold: false
    property bool ready: false
    VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.Stretch }
    Connections { target: out.videoSink; enabled: !root.ready; function onVideoFrameChanged() { root.ready = true; } }
    MediaPlayer { id: player; source: Look.url(root.file); videoOutput: out; loops: MediaPlayer.Infinite; playbackRate: root.speed; onErrorOccurred: root.ready = false }
    onHoldChanged: hold && ready ? player.pause() : player.play()
    Component.onCompleted: player.play()
}
