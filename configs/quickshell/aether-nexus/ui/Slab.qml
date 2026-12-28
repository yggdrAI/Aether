import QtQuick
import qs.components
import qs.core

// The window's glass. Hyprland blurs what is behind it; its tint and density follow what that is.
Item {
    id: root
    default property alias content: inner.data
    readonly property real corner: C.rWindow * Theme.knob("launcher", "radius") / 24
    readonly property var under: Under.mood ?? ({ mean: Under.plain, l: 0.12, hi: Under.plain })
    // Brighter surroundings need denser glass, or the text would be hard to read
    readonly property real bright: Math.max(under.l, 0.6 * (0.3 * under.hi[0] + 0.59 * under.hi[1] + 0.11 * under.hi[2]))
    readonly property real dense: Math.max(0.6, Math.min(0.97, (C.thin + (C.thick - C.thin) * Math.min(1, bright * 1.5)) * Theme.knob("launcher", "opacity")))
    readonly property real mix_: 0.075 * Theme.knob("launcher", "tint")
    property real spin: 0
    property real flash: 0
    function glint(): void { if ((N.conf.look?.effects ?? "full") === "full") g.restart(); }
    ParallelAnimation { id: g; Ease { target: root; property: "spin"; from: 0.05; to: 0.62; duration: Theme.ms(1200) } NumberAnimation { target: root; property: "flash"; from: 0.8; to: 0; duration: Theme.ms(1200); easing.type: Easing.InQuad } }
    ShaderEffect { anchors { fill: parent; margins: -46 } property real strength: Math.min(0.33, C.shade * Theme.knob("launcher", "shadow")); property real soft: 42; property real corner: root.corner; property real drop: 12; property vector2d area: Qt.vector2d(width, height); property vector2d plate: Qt.vector2d(root.width, root.height); fragmentShader: Qt.resolvedUrl("../components/shadow.frag.qsb") }
    Sheet {
        anchors.fill: parent; corner: root.corner; rim: 1; sheen: 1; spin: root.spin; flash: root.flash
        density: root.dense; Behavior on density { Ease { duration: C.slow } }
        tone: Qt.rgba(0.030 + root.under.mean[0] * root.mix_, 0.032 + root.under.mean[1] * root.mix_, 0.039 + root.under.mean[2] * root.mix_, 1); Behavior on tone { ColorAnimation { duration: C.slow } }
        lamp: N.near ? 1 : 0; Behavior on lamp { Ease { duration: C.slow } }
        at: Qt.vector2d(N.ptr.x * width, N.ptr.y * height)
    }
    Item { id: inner; anchors.fill: parent; clip: true }
}
