import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.components
import qs.core
// The sound itself, 60 times a second: 64 bands from 32 Hz to 16 kHz and the outline of the last 40 ms.
// It asks for them only while it can be seen, and never for Spotify's music.
Item {
    id: root
    property string kind: S.conf.viz ?? "bars"
    property bool live: visible
    readonly property bool barred: S.spot && S.playing
    readonly property bool idle: !S.playing && (S.conf.vizSource ?? "music") === "music"
    onLiveChanged: S.ask("viz", { on: live }); Component.onCompleted: if (live) S.ask("viz", { on: true }); Component.onDestruction: S.ask("viz", { on: false })
    Connections { target: S; function onOnChanged() { if (S.on && root.live) S.ask("viz", { on: true }); } function onPlayingChanged() { if (!S.playing) fall.start(); } }
    Timer { id: fall; interval: 300; onTriggered: if (!S.playing) { S.b = S.b.map(() => 0); S.w = S.w.map(() => 0); S.l = [0, 0]; } }
    readonly property real low: S.b.length ? (S.b[4] + S.b[7] + S.b[10] + S.b[13]) / 4 : 0
    function v(i: int): real { return S.b[i] ?? 0; }

    Loader { anchors.fill: parent; active: !root.barred; sourceComponent: ({ wave, bars, circle, minimal, immersive })[root.kind] }

    Component { id: bars; Item { id: bs
        Repeater { model: 64; Item { required property int index; readonly property real h: Math.max(3, root.v(index) * bs.height * 0.72); x: index * bs.width / 64; width: bs.width / 64 - 4
            Rectangle { y: bs.height * 0.76 - height; width: parent.width; height: parent.h; radius: Math.min(5, width / 2); gradient: Gradient { GradientStop { position: 0; color: O.ink } GradientStop { position: 1; color: O.ink_(0.35) } } }
            Rectangle { y: bs.height * 0.76 + 6; width: parent.width; height: parent.h * 0.28; radius: Math.min(5, width / 2); gradient: Gradient { GradientStop { position: 0; color: O.ink_(0.16) } GradientStop { position: 1; color: "transparent" } } } } } } }
    Component { id: minimal; Item { id: ms; Row { anchors.centerIn: parent; spacing: 14; Repeater { model: 9; Rectangle { required property int index; readonly property real m: { let t = 0; for (let k = 0; k < 7; k++) t = Math.max(t, root.v(index * 7 + k)); return t; } width: 14; height: 14 + m * Math.min(300, ms.height * 0.6); radius: 7; anchors.verticalCenter: parent.verticalCenter; color: O.ink } } } } }
    component Line: Shape { id: ln; property real gain: 1; property alias stroke: sp.strokeWidth; property alias tint: sp.strokeColor; preferredRendererType: Shape.CurveRenderer
        ShapePath { id: sp; strokeColor: O.ink; strokeWidth: 2.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: { const w = S.w.length ? S.w : [0, 0], n = w.length - 1; return w.map((y, i) => Qt.point(ln.width * i / n, ln.height / 2 - y * ln.gain * ln.height / 2 * Math.min(1, i / 10, (n - i) / 10))); } } } }
    Component { id: wave; Item { Line { anchors.fill: parent; gain: 0.9; tint: O.ink_(0.16); stroke: 9 } Line { anchors.fill: parent; gain: 0.9 } } }
    component Ring: Item { id: rg; property bool bare: false; readonly property real r: Math.min(width, height) * (0.21 + 0.012 * root.low)
        Repeater { model: 128; Rectangle { required property int index; readonly property int k: index < 64 ? index : 127 - index; width: Math.max(2.5, rg.r * 0.026); height: Math.max(3, root.v(k) * rg.r * 1.05); radius: width / 2; x: rg.width / 2 - width / 2; y: rg.height / 2 - rg.r - 12 - height; color: O.ink_(0.35 + 0.65 * root.v(k)); transform: Rotation { origin.x: width / 2; origin.y: rg.r + 12 + height; angle: 180 + (index + 0.5) * 360 / 128 } } }
        Art { visible: !rg.bare && !S.spot; anchors.centerIn: parent; width: rg.r * 2; height: width; radius: width / 2; source: S.url(S.cover) } }
    Component { id: circle; Ring {} }
    Component { id: immersive; Item { id: im
        Repeater { model: 3; RectangularShadow { required property int index; readonly property real e: [root.low, (root.v(24) + root.v(30)) / 2, (root.v(44) + root.v(52)) / 2][index]; property real soft: e; Behavior on soft { NumberAnimation { duration: Theme.ms(260) } } width: im.height * (0.3 + index * 0.08 + soft * 0.35); height: width; radius: width / 2; blur: im.height * 0.55; x: im.width * [0.26, 0.76, 0.5][index] - width / 2; y: im.height * [0.66, 0.34, 0.98][index] - height / 2; opacity: 0.25 + soft * 0.75; color: index === 1 ? O.b : O.a } }
        Line { y: im.height * 0.3; width: parent.width; height: im.height * 0.4; gain: 0.8; tint: O.ink_(0.22); stroke: 14 } Line { y: im.height * 0.3; width: parent.width; height: im.height * 0.4; gain: 0.8; tint: O.ink_(0.75) }
        Ring { anchors.fill: parent } } }

    Void { visible: root.barred; anchors.centerIn: parent; icon: "graphic_eq"; title: "Not for Spotify"; sub: "Spotify gives other programs no sound data, and its rules forbid tying pictures to its music. The visualizer shows your own files, or whatever else plays on your speakers." }
    T { visible: !root.barred && root.idle; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 } text: "Play one of your files to see its sound"; color: O.faint }
}
