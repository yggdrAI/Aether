import QtQuick
import QtQuick.Effects
import QtMultimedia
import qs.engine

// One wallpaper of any type, sized and positioned. "ready" means it has a picture to show.
Item {
    id: root
    property var item: null      // library entry
    property var opt: ({})
    property bool still: false   // live wallpapers off: show the first frame only
    property bool hold: false    // paused: keep the current frame
    property real dpr: 1
    property real unit: 1        // size relative to the real screen, for previews
    property bool raw: false     // previews play the original instead of converting it
    readonly property bool ready: item !== null && (body.item?.ready ?? false)
    readonly property string path: item?.path ?? ""

    function load(it: var, options: var): void { if (item?.path === it.path && item.ns === it.ns) { opt = options; return; } item = null; opt = options; item = it; }
    function unload(): void { item = null; }

    // Where the picture sits. x and y (0 to 1) choose which part shows, or where it stands if smaller.
    readonly property real nw: item?.w || Math.max(1, width)
    readonly property real nh: item?.h || Math.max(1, height)
    readonly property real ratio: {
        const cover = Math.max(width / nw, height / nh), contain = Math.min(width / nw, height / nh);
        return ({ fit: contain, center: unit / dpr }[opt.fit] ?? cover) * (opt.fit === "fill" ? 1 : opt.zoom ?? 1);
    }
    readonly property bool stretch: opt.fit === "stretch" || item?.kind === "shader"
    readonly property real pw: stretch ? width : nw * ratio
    readonly property real ph: stretch ? height : nh * ratio
    readonly property real px: opt.fit === "fill" ? 0.5 : opt.x ?? 0.5
    readonly property real py: opt.fit === "fill" ? 0.5 : opt.y ?? 0.5
    clip: pw > width + 0.5 || ph > height + 0.5
    layer.enabled: Config.c.look.grey
    layer.effect: MultiEffect { saturation: -1 }

    Rectangle { anchors.fill: parent; color: "#0a0a0b"; visible: root.pw < root.width - 0.5 || root.ph < root.height - 0.5 }
    Loader {
        id: body
        x: (root.width - root.pw) * root.px; y: (root.height - root.ph) * root.py
        width: root.pw; height: root.ph
        active: root.item !== null
        sourceComponent: ({ image: image, video: video, shader: shader })[root.item?.kind] ?? null
    }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: Config.c.look.dim; visible: opacity > 0 }

    component Pic: Image {
        fillMode: Image.Stretch; asynchronous: true; mipmap: false; autoTransform: true
        // Decode no larger than it is drawn
        sourceSize: root.pw * root.dpr < root.nw ? Qt.size(Math.ceil(root.pw * root.dpr), Math.ceil(root.ph * root.dpr)) : undefined
    }
    Component { id: image; Pic { readonly property bool ready: status === Image.Ready; source: Library.url(root.item.path) } }
    Component {
        id: video
        Item {
            id: v
            readonly property string file: root.still ? "" : root.raw ? root.item.path : Library.playable(root.item, root.opt.smooth ?? false)
            readonly property real volume: Config.c.mute ? 0 : root.opt.volume ?? 0
            readonly property string path: root.item.path
            property bool framed: false
            property bool late: false
            readonly property bool ready: framed || (poster.status === Image.Ready && (late || !file))
            Pic { id: poster; anchors.fill: parent; source: Library.url(root.item.poster); visible: !v.framed }
            VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.Stretch; visible: v.framed }
            Timer { interval: 450; running: true; onTriggered: v.late = true } // slow file: start from its first frame
            Connections { target: out.videoSink; enabled: !v.framed; function onVideoFrameChanged() { if (player.file) v.framed = true; } }
            Loader { id: sound; active: v.volume > 0; sourceComponent: AudioOutput { volume: v.volume } }
            MediaPlayer {
                id: player
                property string file: ""
                videoOutput: out; audioOutput: sound.item // without volume the sound is never decoded
                loops: MediaPlayer.Infinite; playbackRate: root.opt.speed ?? 1
                onErrorOccurred: (e, text) => { console.warn("cannot play", v.path, text); v.framed = false; v.late = true; }
            }
            function sync(): void {
                if (player.file !== file) {
                    keep(); framed = false; player.stop(); player.file = file; player.source = Library.url(file);
                    if (file && Engine.positions[path]) player.position = Engine.positions[path];
                }
                if (!file) return;
                // A held video still plays until its first frame is up
                if (root.hold && framed) player.pause(); else player.play();
            }
            function keep(): void { if (player.file && player.position > 0) Engine.positions[path] = player.position; }
            Connections { target: root; function onHoldChanged() { v.sync(); } }
            onFramedChanged: if (framed) sync()
            onFileChanged: sync()
            Component.onCompleted: sync()
            Component.onDestruction: { keep(); player.stop(); }
        }
    }
    Component {
        id: shader
        ShaderEffect {
            id: fx
            readonly property bool ready: status !== ShaderEffect.Error && drawn
            property bool drawn: false
            readonly property string path: root.item.path
            property real time: Engine.positions[path] ?? 20
            readonly property real k: Config.c.performance.shaderScale
            property vector2d res: Qt.vector2d(width * root.dpr * k, height * root.dpr * k)
            fragmentShader: Library.url(root.item.qsb)
            blending: false
            layer.enabled: k < 1; layer.smooth: true; layer.textureSize: Qt.size(Math.round(width * root.dpr * k), Math.round(height * root.dpr * k))
            Timer {
                property real last: 0
                interval: Math.round(1000 / Config.c.performance.shaderFps); repeat: true; running: !root.hold && !root.still
                onRunningChanged: last = Date.now()
                onTriggered: { const n = Date.now(); fx.time += Math.min(0.2, (n - last) / 1000) * (root.opt.speed ?? 1); last = n; }
            }
            Component.onCompleted: Qt.callLater(() => { drawn = true; })
            Component.onDestruction: Engine.positions[path] = time
        }
    }
}
