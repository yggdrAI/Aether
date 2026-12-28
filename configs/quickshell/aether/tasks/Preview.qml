import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.components
import qs.services

// What a window looks like now. Until it has been aether-captured, and if it cannot be, the last small
// picture of it is shown, or its icon. Nothing is aether-captured while "running" is false.
ClippingRectangle {
    id: root
    required property var toplevel
    property bool running: true
    property bool eager: false // looked at closely: a few more pictures a second
    property int every: 1000
    property real corner: 10
    readonly property bool ready: shot.hasContent
    radius: corner; color: Theme.ink(0.06)

    AppIcon { anchors.centerIn: parent; implicitSize: Math.min(48, parent.height * 0.4); icon: Tasks.entry(root.toplevel)?.icon ?? root.toplevel?.wayland?.appId ?? ""; opacity: 0.8; visible: !root.ready && old.status !== Image.Ready }
    Image { id: old; anchors.fill: parent; fillMode: Image.PreserveAspectFit; source: Tasks.thumb(root.toplevel?.address ?? ""); visible: shot.opacity < 1; cache: false; smooth: true }
    ScreencopyView {
        id: shot
        anchors.centerIn: parent
        captureSource: root.toplevel?.wayland ?? null
        constraintSize: Qt.size(root.width, root.height)
        opacity: hasContent ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        // Made smaller in two steps, so text and thin lines stay clean
        layer.enabled: hasContent && width > 0; layer.smooth: true; layer.mipmap: true
        layer.textureSize: Qt.size(Math.ceil(root.width) * 2, Math.ceil(root.height) * 2)
        onHasContentChanged: if (hasContent) store.restart()
    }
    Timer { id: store; interval: 450; onTriggered: if (shot.hasContent && root.toplevel && root.width > 0) { const s = Math.min(1, 420 / root.width); Tasks.keep(root.toplevel.address, shot, shot.width * s, shot.height * s); } }
    // A aether-capture dies if the window changes size during it, so an empty one is started again
    Timer {
        property int empty: 0
        interval: root.eager ? 100 : shot.hasContent ? root.every : 300; repeat: true; running: root.running && root.visible
        onTriggered: {
            if (shot.hasContent) { empty = 0; shot.captureFrame(); }
            else if (++empty >= 2) { empty = 0; shot.captureSource = null; shot.captureSource = Qt.binding(() => root.toplevel?.wayland ?? null); }
        }
    }
}
