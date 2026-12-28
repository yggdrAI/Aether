import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower
import qs.components

// How the lock screen looks. It gets the password only as text to draw dots for; see ../shell.qml.
// The settings page shows this same file as its preview.
Item {
    id: root
    required property var auth
    property var screen: null
    property bool preview: false
    readonly property var c: Look.c
    // Nothing to see while typing, unless the system asks a question that has to be read
    readonly property bool ghost: c.login.style === "invisible" && !auth.asked
    Waves { id: waves; auth: root.auth; on: root.ghost && Look.moves; demo: root.preview && (root.Window.window?.visible ?? false); onKey: beat.restart(); onWrong: no.restart() }
    readonly property bool awake: !ghost && (auth.awake || !c.login.hide || auth.state !== "idle")
    readonly property real room: ghost ? 0 : login.height + 24
    readonly property real unit: Math.max(0.6, Math.min(width / 1920, height / 1080) || 1)
    property bool settled: false // the opening movement is over
    property real enter: 0
    property real staying: auth.state === "ok" ? 0 : 1 // everything but the wallpaper leaves when it opens
    Behavior on staying { NumberAnimation { duration: Look.moves ? 140 : 0; easing.type: Easing.OutCubic } }
    NumberAnimation on enter { id: opening; from: 0; to: 1; duration: Look.moves ? 520 : 1; easing.type: Easing.OutCubic; onFinished: root.settled = true }

    // ---- the wallpaper, and a small blurred copy of it for the glass
    readonly property var picture: Look.ready[screen?.name] ?? Look.ready["*"] ?? null
    readonly property bool rest: UPower.onBattery // nothing moves on battery
    // Loading a video holds everything up for most of a second, so it waits until nobody is typing
    property bool calm: false
    Timer { interval: root.preview ? 300 : 1500; running: root.settled && !root.calm && root.auth.secure && (root.preview || !root.auth.awake && root.auth.typed === "" && root.auth.state === "idle"); onTriggered: root.calm = true }
    Item {
        id: scene
        anchors.fill: parent
        layer.enabled: true
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#1b1b1f" } GradientStop { position: 1; color: "#0b0b0d" } } }
        Picture {
            id: photo
            anchors.fill: parent
            item: root.picture; live: root.c.wall.live && root.calm && !root.rest; hold: root.rest
            opacity: ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 250 } }
            onReadyChanged: if (ready) reading.restart()
            onDrawnChanged: { reading.restart(); faded.restart(); }
            property real wander: 0
            scale: 1 + 0.035 * (1 - root.enter) + 0.05 * wander
            SequentialAnimation on wander { running: root.c.wall.drift && !root.rest && root.settled; loops: Animation.Infinite; NumberAnimation { to: 1; duration: 45000; easing.type: Easing.InOutSine } NumberAnimation { to: 0; duration: 45000; easing.type: Easing.InOutSine } }
        }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: root.auth.state === "ok" ? 0 : Math.min(0.9, root.c.wall.dim); Behavior on opacity { NumberAnimation { duration: Look.moves ? 150 : 0 } } }
    }
    readonly property bool lively: photo.moving || root.c.wall.drift && !root.rest || !settled
    property real haze: auth.state === "ok" ? 0 : Math.min(1, root.c.wall.blur + (awake ? 0.3 : 0))
    Behavior on haze { NumberAnimation { duration: !Look.moves ? 0 : root.auth.state === "ok" ? 150 : 420; easing.type: Easing.InOutQuad } }
    Item {
        anchors.fill: parent
        layer.enabled: waves.busy
        layer.effect: ShaderEffect {
            property real now: waves.now
            property real ratio: root.width / Math.max(1, root.height)
            property real breath: waves.breath * (0.7 + 0.3 * Math.sin(waves.now * 5))
            property point origin: Qt.point((clock.x + clock.width / 2) / root.width, (clock.y + clock.height * 0.42) / root.height)
            property color tint: root.accent
            property color bad: root.light ? "#c8202c" : "#ff4a55"
            property vector4d w0: waves.rings[0]; property vector4d w1: waves.rings[1]; property vector4d w2: waves.rings[2]
            property vector4d w3: waves.rings[3]; property vector4d w4: waves.rings[4]; property vector4d w5: waves.rings[5]
            fragmentShader: Qt.resolvedUrl("wave.frag.qsb")
        }
        MultiEffect { anchors.fill: parent; source: scene; blurEnabled: root.haze > 0.005; blur: root.haze; blurMax: 64; autoPaddingEnabled: false }
    }
    Item {
        id: small
        width: 480; height: 270; visible: false; layer.enabled: true
        ShaderEffectSource { id: shrink; anchors.fill: parent; sourceItem: scene; textureSize: Qt.size(480, 270); live: true }
        MultiEffect { anchors.fill: parent; source: shrink; blurEnabled: true; blur: 1; blurMax: 40; autoPaddingEnabled: false; saturation: 0.1 }
    }
    property ShaderEffectSource frost: ShaderEffectSource { sourceItem: small; live: true; hideSource: true; parent: root; width: 1; height: 1; opacity: 0.001 }

    // ---- light or dark, from what is really there
    readonly property string mark: "@lock" + (preview ? "-preview" : screen?.name ?? "")
    function weigh(area: rect): var { return Under.walls[mark] ? Under.weigh(area, { name: mark, width: width, height: height }, []) : null; }
    function under(item: var): var { Under.rev; settled; const p = item.mapToItem(root, 0, 0); return weigh(Qt.rect(p.x, p.y, item.width, item.height)); }
    function inkFor(item: var): color {
        if (c.colour.ink !== "auto") return c.colour.ink === "black" ? "#16161a" : "#f7f7f8";
        return Theme.inkOn(under(item), false) ? "#16161a" : "#f7f7f8";
    }
    readonly property bool light: c.colour.ink === "auto" ? Theme.lightOn(under(login), false) : c.colour.ink === "black"
    readonly property color ink: light ? "#16161a" : "#f7f7f8"
    readonly property color red: light ? "#b81d27" : "#ff8d92"
    readonly property color accent: c.colour.hue >= 0 ? Qt.hsla(c.colour.hue, 0.6, light ? 0.36 : 0.74, 1) : Theme.accent.hslSaturation < 0.1 ? ink : Qt.hsla(Theme.accent.hslHue, Theme.accent.hslSaturation, light ? 0.36 : 0.74, 1)
    Timer { id: reading; interval: 60; onTriggered: small.grabToImage(r => { reader.keep = r; reader.picture = r.url; reader.loadImage(r.url); reader.requestPaint(); }, Qt.size(96, 54)) }
    Connections { target: Look; function onCChanged() { reading.restart(); } }
    Timer { id: faded; interval: 700; onTriggered: reading.restart() } // once more when the moving picture has faded in
    Timer { interval: 5000; repeat: true; running: photo.moving; onTriggered: reading.restart() }
    Canvas {
        id: reader
        width: 96; height: 54; opacity: 0.002
        renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        property url picture
        property var keep: null
        onImageLoaded: requestPaint()
        onPaint: {
            if (picture == "" || !isImageLoaded(picture)) return;
            const x = getContext("2d"); x.clearRect(0, 0, 96, 54); x.drawImage(picture, 0, 0, 96, 54);
            const d = x.getImageData(0, 0, 96, 54).data, px = []; x.clearRect(0, 0, 96, 54); unloadImage(picture); picture = ""; keep = null;
            for (let j = 1; j < 54; j += 3) for (let i = 1; i < 96; i += 3) { const o = (j * 96 + i) * 4; px.push([d[o] / 255, d[o + 1] / 255, d[o + 2] / 255, 1]); }
            const next = Object.assign({}, Under.walls); next[root.mark] = { cols: 32, rows: 18, px }; Under.walls = next; Under.rev++;
        }
    }

    // ---- where things are
    readonly property string layout: c.layout
    readonly property real edge: width * 0.07
    readonly property real side: c.clock.align === "auto" ? (layout === "left" || layout === "split" ? -1 : 0) : ({ left: -1, middle: 0, right: 1 })[c.clock.align] ?? 0
    Frost {
        visible: root.layout === "card"
        face: root; radius: 34
        width: Math.max(440, clock.width + 96); height: clock.height + root.room + 96
        anchors.centerIn: parent; opacity: root.enter
    }
    Clock {
        id: clock
        unit: root.unit * (root.layout === "card" ? 0.72 : 1); side: root.side
        ink: root.layout === "card" ? root.ink : root.inkFor(clock)
        Behavior on ink { ColorAnimation { duration: 300 } }
        readonly property real left_: root.layout === "left" || root.layout === "split" ? root.edge : (root.width - width) / 2
        readonly property real top_: root.layout === "centre" ? root.height * 0.13 : root.layout === "card" ? (root.height - height - root.room) / 2 : root.layout === "split" ? root.height - height - root.height * 0.1 : (root.height - height - root.room) / 2
        x: Math.max(8, Math.min(root.width - width - 8, left_ + root.c.clock.x * root.width / 2)); y: Math.max(8, Math.min(root.height - height - 8, top_ + root.c.clock.y * root.height / 2)) - (1 - root.enter) * 18
        opacity: root.enter * (root.auth.state === "ok" ? 0 : 1)
        property real pulse: 0
        property real shake: 0
        scale: 1 + pulse * 0.014 + (root.ghost && root.auth.state === "ok" ? 0.06 : 0)
        Behavior on scale { enabled: root.auth.state === "ok"; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        transform: Translate { x: clock.shake }
        SequentialAnimation { id: beat; NumberAnimation { target: clock; property: "pulse"; to: 1; duration: 60; easing.type: Easing.OutQuad } NumberAnimation { target: clock; property: "pulse"; to: 0; duration: 320; easing.type: Easing.OutCubic } }
        SequentialAnimation { id: no; loops: 2; NumberAnimation { target: clock; property: "shake"; to: 14; duration: 45 } NumberAnimation { target: clock; property: "shake"; to: -14; duration: 85 } NumberAnimation { target: clock; property: "shake"; to: 0; duration: 50 } }
        Behavior on opacity { enabled: root.settled; NumberAnimation { duration: 140 } }
    }
    Login {
        id: login
        face: root; auth: root.auth; side: root.layout === "left" ? -1 : 0
        ink: root.ink
        x: root.layout === "left" ? root.edge : root.layout === "split" ? root.width - width - root.edge * 1.3 : (root.width - width) / 2
        y: (root.layout === "centre" ? root.height * 0.93 - height : root.layout === "card" ? (root.height + clock.height + 24 - height) / 2 : root.layout === "split" ? (root.height - height) / 2 : (root.height + clock.height + 40 - height) / 2) + (shown > 0 ? (1 - shown) * 14 : 14)
        property real shown: root.awake ? 1 : 0
        Behavior on shown { NumberAnimation { duration: Look.moves ? 240 : 0; easing.type: Easing.OutCubic } }
        opacity: shown * root.enter; visible: opacity > 0.01
    }
    Label { // says how, while the field is away
        anchors { horizontalCenter: login.horizontalCenter; bottom: parent.bottom; bottomMargin: root.height * 0.07 }
        color: root.inkFor(this); opacity: (1 - login.shown) * root.enter * 0.8; visible: opacity > 0.01
        textFormat: Text.PlainText
        // Without a field, words only for what no picture can say: caps lock, a locked account
        text: !root.ghost ? "Press any key to unlock" : root.auth.message && (root.auth.message !== "Wrong password" || !Look.moves) ? root.auth.message : root.auth.caps && root.auth.awake ? "Caps Lock is on" : ""; font.pixelSize: 13
    }
    Notes {
        id: notes
        face: root; ink: root.ink; width: 340
        opacity: root.enter * root.staying
        x: root.layout === "centre" || root.layout === "card" ? (root.layout === "card" ? root.width - width - root.edge : (root.width - width) / 2) : root.layout === "split" ? root.edge : root.width - width - root.edge
        y: root.layout === "centre" ? clock.y + clock.height + 36 : root.layout === "split" ? root.height * 0.1 : (root.height - height) / 2
    }
    Info { id: info; anchors { top: parent.top; right: parent.right; topMargin: 22; rightMargin: 28 } ink: root.inkFor(info); opacity: root.enter * root.staying }
    Song { id: song; anchors { bottom: parent.bottom; left: parent.left; bottomMargin: 24; leftMargin: 28 } ink: root.inkFor(song); opacity: root.enter * root.staying }
}
