import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import qs.tasks

// Every window of the app under the pointer, on any workspace or display, above its dock icon.
// A surface of its own that exists only while it is seen, so the dock's stays small and nothing is
// aether-captured or drawn while hidden. Always dark: the pictures are what matters, not the glass.
PanelWindow {
    id: root
    required property var dock
    readonly property bool shown: dock.peekWindows.length > 0 && dock.menuApp === null
    readonly property bool hovered: shown && over.hovered
    readonly property alias menuOpen: windowMenu.open
    function closeMenu(): void { windowMenu.close(); }

    // What is shown stays as it was while it fades
    property var windows: []
    property string app: ""
    property real mid: 0
    function follow(): void {
        const now = dock.peekWindows;
        if (!now.length) return;
        // After closing one window the pointer may end up beside the smaller card: that must not dismiss it
        if (app !== dock.peekId) { kept.on = false; list.contentX = 0; }
        else if (now.length < windows.length && hovered) { kept.x = card.x; kept.width = card.width; kept.on = true; }
        app = dock.peekId; windows = now; mid = dock.middle(dock.peekIndex) + dock.sideways;
    }
    Connections { target: root.dock; function onPeekWindowsChanged() { root.follow(); } function onPeekIndexChanged() { root.follow(); } }
    onHoveredChanged: if (!hovered) kept.on = false
    onVisibleChanged: if (!visible) { kept.on = false; list.contentX = 0; }

    // ---- sizes: all pictures equally high, a little smaller if there are many, then they scroll
    readonly property int pad: 6
    readonly property int gap: 8
    readonly property int foot: 28 // icon and title
    readonly property int below: 38 // room for the shadow
    readonly property real most: Math.round(Math.max(150, Math.min(300, screen.height * 0.2)))
    readonly property real room: Math.floor(screen.width * 0.9)
    readonly property var shapes: windows.map(t => { const r = Tasks.rect(t); return r && r.w > 0 && r.h > 0 ? r.w / r.h : 1.6; })
    function wide(shape: real, h: real): real { return Math.round(Math.max(h * 0.6, Math.min(h * 1.9, h * shape))); }
    readonly property real h: {
        const spare = room - 2 * pad - (shapes.length - 1) * gap, sum = shapes.reduce((a, s) => a + wide(s, most), 0);
        return Math.floor(most * Math.max(0.72, Math.min(1, spare / Math.max(1, sum))));
    }
    readonly property var widths: shapes.map(s => wide(s, h))
    readonly property real tall: Math.round(Math.max(1, ...shapes.map((s, i) => Math.min(h, widths[i] / s))))
    readonly property real full: widths.reduce((a, w) => a + w, 0) + Math.max(0, widths.length - 1) * gap + 2 * pad

    screen: dock.screen
    visible: shown || t > 0.001
    anchors { left: true; right: true; bottom: true }
    margins.bottom: 100 - below // the card ends 100px above the screen's edge, clear of the magnified icons
    implicitHeight: below + most + foot + 2 * pad + 44
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-peek"
    WlrLayershell.layer: dock.immersive ? WlrLayer.Overlay : WlrLayer.Top
    mask: Region {
        item: root.shown ? bridge : null
        Region { item: root.shown && kept.on ? kept : null }
        Region { item: windowMenu.open ? windowMenu.card : null }
    }

    property real t: shown && backingWindowVisible ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.time("menus", root.shown ? 180 : 140); easing.type: root.shown ? Easing.OutCubic : Easing.InOutQuad } }

    HoverHandler { id: over }
    // Down to the dock's own input area, so the pointer can cross
    Item { id: bridge; x: card.x; width: card.width; y: card.y; height: root.height - (92 - root.margins.bottom) - y }
    Item { id: kept; property bool on: false; y: bridge.y; height: bridge.height }

    Item {
        id: card
        width: Math.min(root.room, root.full); height: root.tall + root.foot + 2 * root.pad
        x: Math.round(Math.max(12, Math.min(root.width - width - 12, root.mid - width / 2))); y: root.height - root.below - height
        opacity: root.t; visible: root.t > 0.001
        readonly property bool settled: root.t > 0.5
        Behavior on x { enabled: card.settled; NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
        Behavior on width { enabled: card.settled; NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
        Behavior on height { enabled: card.settled; NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
        transform: [
            Scale { origin.x: root.mid - card.x; origin.y: card.height; xScale: 1 - Theme.away("menus", 0.03) * (1 - root.t); yScale: xScale },
            Translate { y: Theme.away("menus", 8) * (1 - root.t) }
        ]
        HoverHandler { onHoveredChanged: if (hovered) kept.on = false }

        readonly property real corner: Math.min(24, 14 * Theme.knob("previews", "radius") / 24)
        ShaderEffect { // drawn only outside the card
            readonly property real knob: Theme.knob("previews", "shadow")
            visible: knob > 0
            anchors { fill: parent; margins: -34 }
            property real strength: Math.min(0.33, 0.3 * knob) // under the blur rule's ignore_alpha
            property real soft: 28
            property real corner: card.corner
            property real drop: 5
            property vector2d area: Qt.vector2d(width, height)
            property vector2d plate: Qt.vector2d(card.width, card.height)
            fragmentShader: Qt.resolvedUrl("../components/shadow.frag.qsb")
        }
        Rectangle {
            anchors.fill: parent; radius: card.corner
            color: Qt.rgba(0.055, 0.055, 0.062, Math.max(0.6, Math.min(0.97, 0.84 * Theme.knob("previews", "opacity"))))
            border { width: 1; color: Qt.rgba(1, 1, 1, Math.min(0.3, 0.1 * Theme.knob("previews", "border"))) }
        }
        WheelHandler {
            orientation: Qt.Vertical | Qt.Horizontal; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => list.contentX = Math.max(0, Math.min(list.end, list.contentX - (e.angleDelta.y || e.angleDelta.x)))
        }
        ListView {
            id: list
            anchors { fill: parent; margins: root.pad }
            orientation: ListView.Horizontal; spacing: root.gap; clip: true; boundsBehavior: Flickable.StopAtBounds
            readonly property real end: Math.max(0, root.full - 2 * root.pad - width)
            interactive: false // scrolled by the wheel or two fingers, below; dragging would get in the way of clicks
            onEndChanged: contentX = Math.min(contentX, end)
            model: ScriptModel { values: root.visible ? root.windows : [] }
            displaced: Transition { NumberAnimation { property: "x"; duration: Theme.ms(180); easing.type: Easing.OutCubic } }
            delegate: PeekCard {
                required property var modelData
                required property int index
                width: root.widths[index] ?? root.h; height: list.height
                toplevel: modelData; shape: root.shapes[index] ?? 1.6; tall: root.tall; running: root.shown
                onChosen: { Compositor.focusWindow(modelData.wayland); root.dock.peekId = ""; }
                onMenu: (x, y) => { const p = mapToItem(windowMenu, x, y); windowMenu.popup(modelData, p.x, p.y); }
            }
        }
    }
    WindowMenu { id: windowMenu; onActed: what => { if (what !== "send") root.dock.peekId = ""; } }
}
