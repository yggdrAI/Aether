import QtQuick
import qs.core
import qs.components
// Projects a thing in three dimensions: an icon, a symbol, some text, or (core) a sphere of points
Item {
    id: root
    property var it: null
    property bool core: !it || !it.id || it.kind === "ai" || it.kind === "web" && !it.img
    property bool busy: false
    readonly property string fx: N.conf.look?.effects ?? "full"
    readonly property bool runs: visible && opacity > 0 && N.up && fx === "full"
    readonly property string key: it ? it.id + it.title : ""
    property var now: null // what is being shown
    onKeyChanged: swap.restart()
    Component.onCompleted: { now = it; rise.restart(); }
    Timer { id: swap; interval: 45; onTriggered: { const same = root.now?.img === root.it?.img && root.now?.icon === root.it?.icon && root.now?.kind === root.it?.kind && root.it?.kind !== "sum"; root.now = root.it; if (!same) rise.restart(); } }
    Connections { target: N; function onUpChanged() { if (N.up) rise.restart(); } }
    NumberAnimation { id: rise; target: fxi; property: "show"; from: root.fx === "full" ? 0 : 1; to: 1; duration: Theme.ms(520); easing.type: Easing.OutCubic }
    property bool bare: false
    Thing { id: thing; it: root.now }
    ShaderEffect { id: fxi; anchors.fill: parent; visible: root.fx !== "off"
        property variant src: thing.tex
        property real time: 3
        property real show: 1
        property real yaw: 0.42 * Math.sin(time * 0.55) + turn
        property real pitch: 0.05 * Math.sin(time * 0.4) + nod
        property real energy: root.busy ? 1 : 0
        property real core: root.core ? 1 : 0
        property real tone: root.now?.kind === "emoji" ? 0.85 : 0
        property real turn: (N.ptr.x - 0.5) * 0.7
        property real nod: (N.ptr.y - 0.5) * -0.35
        property real bare: root.bare ? 1 : 0
        property vector2d size: Qt.vector2d(width, height)
        property color tint: C.ice
        Behavior on turn { SmoothedAnimation { velocity: -1; duration: Theme.ms(500) } } Behavior on nod { SmoothedAnimation { velocity: -1; duration: Theme.ms(500) } }
        Behavior on core { NumberAnimation { duration: Theme.ms(320); easing.type: Easing.InOutQuad } } Behavior on energy { NumberAnimation { duration: Theme.ms(500) } }
        fragmentShader: Qt.resolvedUrl("../fx/holo.frag.qsb")
        Timer { interval: 16; repeat: true; running: root.runs; property real was: 0; onRunningChanged: was = 0; onTriggered: { const t = Date.now(); if (was) fxi.time = (fxi.time + Math.min(0.1, (t - was) / 1000)) % 3600; was = t; } } }
    ShaderEffect { visible: root.fx === "off" && !root.core; anchors.centerIn: parent; width: 96; height: 96; property variant src: thing.tex; property real tone: 0; property real lift: 1; fragmentShader: Qt.resolvedUrl("../fx/silver.frag.qsb") }
}
