import QtQuick

// A generative wallpaper, at half resolution and 30 frames a second
ShaderEffect {
    id: root
    property string file
    property real speed: 1
    property bool hold: false
    property bool drawn: false
    readonly property bool ready: drawn && status !== ShaderEffect.Error
    property real time: 20
    property vector2d res: Qt.vector2d(width / 2, height / 2)
    fragmentShader: Look.url(file)
    blending: false
    layer.enabled: true; layer.smooth: true; layer.textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
    Timer { interval: 33; repeat: true; running: !root.hold; onTriggered: root.time += 0.033 * root.speed }
    Component.onCompleted: Qt.callLater(() => { drawn = true; })
}
