import QtQuick
import qs.core
import qs.components
// The selected thing as an object you could pick up. It turns a little, and towards the pointer.
Item {
    id: root
    property var it: null
    property bool busy: false
    readonly property bool core: !it || !it.id || it.kind === "ai" || it.kind === "web" && !it.img
    readonly property string fx: N.conf.look?.effects ?? "full"
    readonly property string key: it ? it.id + it.title : ""
    property var now: null
    onKeyChanged: swap.restart()
    Component.onCompleted: now = it
    Timer { id: swap; interval: 30; onTriggered: { const a = root.now, b = root.it, same = a?.img === b?.img && a?.icon === b?.icon && a?.kind === b?.kind && b?.kind !== "sum"; root.now = b; if (!same && root.fx !== "off") rise.restart(); } }
    Connections { target: N; function onUpChanged() { if (N.up && root.fx !== "off") rise.restart(); } }
    Ease { id: rise; target: obj; property: "show"; from: 0.15; to: 1; duration: Theme.ms(460) }
    Thing { id: thing; it: root.now }
    ShaderEffect { id: obj; anchors.fill: parent; opacity: root.core ? 0 : 1; visible: opacity > 0; Behavior on opacity { Ease {} }
        property variant src: thing.tex
        property real time: 2.4
        property real show: 1
        property real yaw: 0.19 * Math.sin(time * 0.5) + turn + (1 - show) * 0.55
        property real pitch: 0.025 * Math.sin(time * 0.37) + nod
        property real glyph: thing.glyph ? 1 : 0
        property real turn: root.fx === "full" ? (N.ptr.x - 0.5) * 0.55 : 0
        property real nod: root.fx === "full" ? (N.ptr.y - 0.5) * -0.25 : 0
        readonly property vector2d size: Qt.vector2d(width, height)
        property color tint: C.ice
        Behavior on turn { SmoothedAnimation { velocity: -1; duration: Theme.ms(600) } } Behavior on nod { SmoothedAnimation { velocity: -1; duration: Theme.ms(600) } }
        fragmentShader: Qt.resolvedUrl("../fx/solid.frag.qsb")
        Timer { interval: 16; repeat: true; running: obj.visible && N.up && root.fx === "full"; property real was: 0; onRunningChanged: was = 0; onTriggered: { const t = Date.now(); if (was) obj.time = (obj.time + Math.min(0.1, (t - was) / 1000)) % 3600; was = t; } } }
    Loader { anchors.fill: parent; active: root.core || opacity > 0; opacity: root.core ? 1 : 0; Behavior on opacity { Ease {} } sourceComponent: Holo { core: true; bare: true; busy: root.busy } }
}
