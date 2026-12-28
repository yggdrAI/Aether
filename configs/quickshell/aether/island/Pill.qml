import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.services

// The island: a capsule of dark glass at the top centre, one on each display. The surface always has the same size and is
// clear; only the capsule in it changes, so nothing jumps, and clicks beside it reach what is below. What it shows: services/Island.qml.
PanelWindow {
    id: win
    required property var modelData
    readonly property string name: modelData.name
    readonly property bool mine: Island.screen === name || Island.screen === "" && modelData === Quickshell.screens[0]
    // A window has the display to itself: only news is shown there, and otherwise there is no surface at all
    readonly property var space: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
    readonly property bool full: Immersive.on(name) || (space?.hasFullscreen ?? false) && ToplevelManager.toplevels.values.some(t => t.fullscreen && t.screens.includes(modelData))
    readonly property bool quiet: Settings.islandQuiet && full && !Immersive.on(name) // a game or a film: only what is urgent
    readonly property bool other: Settings.islandDisplays === "active" && (Hyprland.focusedMonitor?.name ?? name) !== name
    readonly property bool covered: full || other || Ui.panel === "session" || Tasks.overview

    // ---- what: kind, large or small, and the thing itself
    readonly property var view: {
        if (mine && Island.opened) return { face: ({ media: "player", note: "bigNote", glance: "glance", volume: "bigLevel", mic: "bigLevel", brightness: "bigLevel" })[Island.opened] ?? "about", id: Island.opened, d: Object.assign({}, Island.openedEvent, { kind: Island.opened, note: Island.openedNote }) };
        if (mine && Island.level) return { face: "level", id: Island.level, d: { kind: Island.level } };
        const e = Island.event;
        if (mine && e && !(full && e.kind === "song") && !(quiet && e.rank < 2)) return { face: e.kind === "song" ? "song" : "event", id: e.kind + (e.id ?? "") + (e.title ?? ""), d: e };
        if (mine && Island.note && !(quiet && !Island.note.critical)) return { face: "note", id: String(Island.note.key), d: { kind: "note", note: Island.note } };
        if (covered || !Island.activity) return { face: "", id: "", d: { kind: "idle" } };
        if (peek && Island.activity === "media") return { face: "song", id: "song", d: { kind: "song" } };
        return { face: Island.activity === "media" ? "media" : "task", id: Island.activity, d: { kind: Island.activity } };
    }
    readonly property string key: view.face + "/" + view.id
    readonly property bool gone: covered && view.face === ""
    readonly property bool large: mine && Island.opened !== ""

    // Resting on the small player shows what is playing; a click opens it
    property bool peek: false
    readonly property bool rests: over.hovered && Island.activity === "media"
    onRestsChanged: { if (rests) enter.restart(); else { enter.stop(); peek = false; } }
    Timer { id: enter; interval: 180; onTriggered: win.peek = true }

    screen: modelData
    visible: !gone || pill.opacity > 0.01
    anchors.top: true
    implicitWidth: 480; implicitHeight: 286 + Settings.islandOffset // room for the shadow on each side
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: win.gone ? null : pill }
    WlrLayershell.namespace: "aether-island"
    WlrLayershell.layer: WlrLayer.Overlay // above windows that fill the screen; it never changes layer

    // ---- two places for contents, so that the old one can leave while the new one arrives
    property int turn: 0
    onKeyChanged: change()
    Component.onCompleted: change()
    function change(): void { const to = [one, two][1 - turn]; to.fill(view); turn = 1 - turn; aim(); }
    onViewChanged: [one, two][turn].d = view.d
    readonly property var parts: ({ media: media, task: task, song: song, level: level, bigLevel: bigLevel, event: event, about: about, player: player, glance: glance, note: note, bigNote: bigNote })
    Component { id: media; SmallMedia {} }
    Component { id: task; SmallTask {} }
    Component { id: song; Song {} }
    Component { id: level; Level {} }
    Component { id: bigLevel; Level { large: true } }
    Component { id: event; Event {} }
    Component { id: about; About {} }
    Component { id: player; Player {} }
    Component { id: glance; Glance {} }
    Component { id: note; Note {} }
    Component { id: bigNote; Note { large: true } }

    // ---- the shape follows a spring: it keeps its speed when the goal changes halfway, and at rest it costs nothing
    readonly property real most: Math.min(modelData.width - 24, implicitWidth - 56)
    readonly property var goal: { const i = [one, two][turn].item; return i ? [Math.min(most, i.implicitWidth), Math.min(250, i.implicitHeight)] : over.hovered && !Island.still ? [idle[0] + 10, idle[1] + 2] : idle; }
    readonly property var idle: [76, 22]
    property real w: 76
    property real h: 22
    property bool grows: true
    property real vw: 0
    property real vh: 0
    onGoalChanged: aim()
    function aim(): void {
        Island.shape = `${view.face || "idle"} ${goal[0]}x${goal[1]}`;
        const there = w === goal[0] && h === goal[1];
        if (Island.still || !visible && !spring.running) { spring.running = false; w = goal[0]; h = goal[1]; vw = vh = 0; if (!there && visible && Theme.motionOn) blink.restart(); }
        else if (!there) { grows = goal[0] * goal[1] > w * h; spring.running = true; }
    }
    FrameAnimation {
        id: spring
        running: false
        onTriggered: {
            const f = (Island.busy ? 34 : win.grows ? 21 : 31) / Math.max(0.3, Theme.pace), c = 2 * f * (Island.busy || !win.grows ? 1 : 1 - 0.45 * Math.min(1, Theme.springy * Island.lively)), k = f * f, to = win.goal; // there in about 210 ms, back in 200; only growing has a little give
            let t = Math.min(0.05, frameTime), w = win.w, h = win.h, a = win.vw, b = win.vh;
            while (t > 0) { const s = Math.min(t, 0.004); a += (k * (to[0] - w) - c * a) * s; w += a * s; b += (k * (to[1] - h) - c * b) * s; h += b * s; t -= s; }
            if (Math.abs(to[0] - w) + Math.abs(to[1] - h) < 0.3 && Math.abs(a) + Math.abs(b) < 6) { w = to[0]; h = to[1]; a = b = 0; running = false; }
            win.w = w; win.h = h; win.vw = a; win.vh = b;
        }
    }

    NumberAnimation { id: blink; target: pill; property: "veil"; from: 0; to: 1; duration: 170; easing.type: Easing.OutQuad } // reduced motion: the new size fades in

    ShaderEffect { // the desktop's soft shadow, only outside the capsule and larger the more it is opened
        readonly property real size: 0.3 + 0.4 * Math.min(1, Math.max(0, (win.h - 22) / 120))
        x: pill.x - pad; y: pill.y - pad; width: pill.width + 2 * pad; height: pill.height + 2 * pad
        opacity: pill.opacity
        readonly property real pad: Math.ceil(38 * size)
        property real strength: 0.32
        property real soft: 34 * size
        property real corner: pill.radius
        property real drop: 7 * size
        property vector2d area: Qt.vector2d(width, height)
        property vector2d plate: Qt.vector2d(pill.width, pill.height)
        fragmentShader: Qt.resolvedUrl("../components/shadow.frag.qsb")
    }
    Rectangle { // graphite edge, lit from above
        id: pill
        property real veil: 1
        x: (win.width - width) / 2
        y: Math.max(4, 21 - win.h / 2) + Settings.islandOffset - (win.gone ? Theme.away("notices", 10) : 0) // level with the status bar, growing downwards
        width: Math.max(20, win.w); height: Math.max(12, win.h)
        radius: Math.min(height / 2, 28)
        gradient: Gradient { GradientStop { position: 0; color: Tint.rim } GradientStop { position: 0.55; color: Tint.edge } GradientStop { position: 1; color: Tint.edge } }
        clip: true
        opacity: win.gone ? 0 : veil
        Behavior on opacity { enabled: !blink.running; NumberAnimation { duration: Theme.normal } }
        Behavior on y { enabled: !spring.running; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors { fill: parent; margins: 1 } radius: parent.radius - 1
            gradient: Gradient { GradientStop { position: 0; color: Tint.top } GradientStop { position: Math.min(0.6, 26 / Math.max(26, pill.height)); color: Tint.body } GradientStop { position: 1; color: Tint.body } }
        }

        HoverHandler { id: over; onHoveredChanged: { if (win.mine || win.large) Island.hovered = hovered; if (hovered) leave.stop(); else if (win.large) leave.restart(); } }
        Timer { id: leave; interval: 900; onTriggered: if (win.large && !over.hovered) Island.close() }
        // Opened with the keyboard, or left before the pointer got there
        Timer { interval: 6000 * Island.stay; running: win.large && !over.hovered; onTriggered: Island.close() }
        MouseArea {
            anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.large ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: e => {
                if (e.button === Qt.RightButton) { if (Island.opened) Island.close(); else if (Island.level) Island.level = ""; else if (Island.event) Island.next(); else if (Island.note) Notifs.hideToast(Island.note); return; }
                if (win.large) return Island.close();
                const k = win.view.d.kind; if (k === "warning") return Island.next();
                Island.open(k === "song" ? "media" : k === "output" ? "volume" : k === "idle" ? (Island.song && Settings.islandMedia ? "media" : "glance") : k, win.name);
            }
        }
        component Slot: Item {
            id: slot
            property string face: ""
            property var d: null
            readonly property bool on: this === [one, two][win.turn]
            readonly property alias item: load.item
            function fill(v: var): void { d = v.d; face = v.face; }
            x: Math.round((pill.width - width) / 2); width: load.item?.implicitWidth ?? 0; height: load.item?.implicitHeight ?? 0
            enabled: on; visible: opacity > 0.01; opacity: on ? 1 : 0; scale: on || Island.busy ? 1 : 1 - 0.05 * Island.lively
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: slot.on ? Theme.ms(50) : 0 } NumberAnimation { duration: slot.on ? Theme.ms(150) : Theme.ms(120); easing.type: Easing.OutQuad } } }
            Behavior on scale { NumberAnimation { duration: Theme.ms(200); easing.type: Easing.OutCubic } }
            Loader { id: load; active: slot.face !== "" && (slot.on || slot.visible); sourceComponent: win.parts[slot.face] ?? null; onLoaded: { item.d = Qt.binding(() => slot.d); item.shown = Qt.binding(() => slot.on && win.visible); } }
        }
        Slot { id: one }
        Slot { id: two }
    }
}
