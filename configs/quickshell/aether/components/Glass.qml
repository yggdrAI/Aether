import QtQuick
import QtQuick.Shapes
import Quickshell

// The desktop's one material. Hyprland blurs what is behind it (aether-glass layer rule); this
// adds a tint taken from whatever lies there, a rim that catches light from above, a faint
// sheen and a soft shadow. How each part looks is worked out in Theme.material().
// The shadow stays fainter than that rule's ignore_alpha (0.36) and the glass denser.
Item {
    id: root
    property string part: "panels" // which component's settings apply, see Theme.parts
    property real radius: Theme.radiusLarge
    property real depth: 1 // shadow size; it needs about 40px of room at 1
    property bool steady: false // always on screen: looks again when something changes, not all the time
    property bool wall: false   // looks at the wallpaper only, not at the windows in front of it
    property bool own: false    // picks light or dark for itself instead of following the other panels
    property var spot: null     // where it is on the screen, if its window cannot tell
    default property alias content: inner.data
    property alias clipContent: inner.clip

    readonly property real corner: Math.min(Math.min(width, height) / 2, radius * Theme.knob(part, "radius") / 24)
    property var tones: null
    property bool ownLight: false
    readonly property bool light: own ? ownLight : Theme.light
    readonly property color ink: light ? "#16161a" : "#f4f4f5"
    readonly property var look: Theme.material(part, tones ?? Under.mood, light)
    readonly property bool clear: look.fill.a === 0

    // ---- what is behind it
    readonly property var win: root.QsWindow.window
    readonly property bool up: visible && opacity > 0.01 && width > 1 && (win?.visible ?? false)
    property bool blending: false // colours change at once while hidden, softly once shown
    function look_(): void {
        if (!up || !Under.host) return;
        const area = spot ?? Under.place(root, win), screen = win.screen, t = wall ? Under.wallTones(screen) : Under.tones(area, screen, "");
        if (own) ownLight = Theme.clear(part) ? Theme.inkOn(t, ownLight) : Theme.lightOn(t, ownLight);
        if (!Under.same(tones, t)) tones = t;
        if (!steady) Under.show(root, area, screen, t);
    }
    onUpChanged: { if (up) { look_(); soften.restart(); } else { Under.hide(root); soften.stop(); blending = false; } }
    Component.onCompleted: if (up) { look_(); soften.restart(); }
    Component.onDestruction: Under.hide(root)
    Timer { id: soften; interval: 30; onTriggered: root.blending = true }
    Timer { id: moved; interval: 90; onTriggered: root.look_() }
    onXChanged: if (up) moved.restart()
    onYChanged: if (up) moved.restart()
    onWidthChanged: if (up) moved.restart()
    onHeightChanged: if (up) moved.restart()
    onSpotChanged: if (up) moved.restart()
    Connections { target: Under; enabled: root.up; function onRevChanged() { root.look_(); } }

    Connections { target: Theme; enabled: root.own; function onModeChanged() { root.look_(); } function onOwnChanged() { root.look_(); } function onBrightChanged() { root.look_(); } }

    property color fill: look.fill
    property color rim: look.rim
    property color edge: look.edge
    property color sheen: look.sheen
    Behavior on fill { enabled: root.blending; ColorAnimation { duration: Theme.ms(480); easing.type: Easing.InOutQuad } }
    Behavior on rim { enabled: root.blending; ColorAnimation { duration: Theme.ms(480) } }
    Behavior on edge { enabled: root.blending; ColorAnimation { duration: Theme.ms(480) } }
    Behavior on sheen { enabled: root.blending; ColorAnimation { duration: Theme.ms(480) } }

    ShaderEffect {
        visible: root.depth > 0 && root.look.shadow > 0 && !root.clear
        anchors { fill: parent; margins: -Math.ceil(38 * size) }
        readonly property real size: root.depth * root.look.spread
        property real strength: root.look.shadow
        property real soft: Math.max(1, 34 * size)
        property real corner: root.corner
        property real drop: 7 * size
        property vector2d area: Qt.vector2d(width, height)
        property vector2d plate: Qt.vector2d(root.width, root.height)
        fragmentShader: Qt.resolvedUrl("shadow.frag.qsb")
    }
    Rectangle { anchors.fill: parent; radius: root.corner; color: root.fill }
    Rectangle { // light falling on the upper part
        visible: root.sheen.a > 0.002
        width: parent.width; height: Math.min(parent.height, 220); radius: root.corner
        gradient: Gradient {
            GradientStop { position: 0; color: root.sheen }
            GradientStop { position: 1; color: Qt.alpha(root.sheen, 0) }
        }
    }
    Item { id: inner; anchors.fill: parent }
    Shape {
        visible: !root.clear
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1; fillRule: ShapePath.OddEvenFill
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: root.width * 0.25; y2: root.height
                GradientStop { position: 0; color: root.rim }
                GradientStop { position: 0.35; color: root.edge }
                GradientStop { position: 0.8; color: root.edge }
                GradientStop { position: 1; color: Qt.alpha(root.rim, root.rim.a * 0.5) }
            }
            PathRectangle { width: root.width; height: root.height; radius: root.corner }
            PathRectangle { x: 1; y: 1; width: Math.max(0, root.width - 2); height: Math.max(0, root.height - 2); radius: Math.max(0, root.corner - 1) }
        }
    }
}
