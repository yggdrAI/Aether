import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.engine
import qs.components

// The background of one monitor. Wayland has no per-workspace background, so this one
// surface changes its picture whenever the monitor's workspace changes.
PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#0a0a0b"
    mask: Region {}
    WlrLayershell.namespace: "aether-wallpaper"
    WlrLayershell.layer: WlrLayer.Background

    readonly property var hypr: Hyprland.monitorFor(modelData)
    readonly property var space: hypr?.activeWorkspace ?? null
    readonly property string ws: Engine.wsKey(space)
    readonly property bool full: (space?.hasFullscreen ?? false) || Engine.maxed.includes(String(space?.id))
    readonly property bool covered: full || (Config.c.performance.pause === "windows" && (space?.toplevels.values.length ?? 0) > 0)
    readonly property bool resting: Engine.resting || (Config.c.performance.pause !== "never" && covered)

    property Item front: a
    property Item back: b
    property string wanted: ""      // path being loaded or shown
    property var waiting: null      // arrived during a transition
    property bool loading: false
    property string lastWs: ""
    property string kind: "crossfade"
    property int ms: 400

    readonly property list<string> names: ["fade", "crossfade", "wipe", "wave", "grow", "center", "outer", "slide", "dissolve"]

    function update(reason: string): void {
        const entering = reason === "workspace", path = Engine.pick(modelData.name, ws, entering, full && Config.c.performance.holdShows), item = Library.byPath[path];
        if (!item) return;
        const opt = Engine.options(path, modelData.name);
        if (path === wanted) { // same picture: only its options may have changed
            if (waiting) waiting.opt = opt;
            else (loading ? back : front).load(item, opt);
        } else {
            wanted = path;
            const job = { item, opt, entering, dir: Math.sign(Number(ws) - Number(lastWs)) || 1 };
            if (blending) { waiting = job; if (anim.running) hurry(); } else begin(job);
        }
        lastWs = ws;
        Engine.report(modelData.name, { path, ws, key: Engine.matchKey(modelData.name, ws) });
    }
    function begin(job: var): void {
        if (front.path === job.item.path) { back.unload(); loading = false; return; } // switched away and back
        const t = Config.c.transition;
        kind = Engine.transitionFor(ws); ms = front.item ? (job.entering ? t.workspaceMs : t.changeMs) : 300;
        fx.dir = kind === "slide" ? Qt.vector2d(job.entering ? job.dir : 1, 0) : [Qt.vector2d(1, 0), Qt.vector2d(-1, 0), Qt.vector2d(0.8, 0.6), Qt.vector2d(-0.8, 0.6)][job.entering ? (job.dir > 0 ? 1 : 0) : Math.floor(Math.random() * 4)];
        fx.origin = Qt.vector2d(0.12 + Math.random() * 0.76, 0.12 + Math.random() * 0.76);
        loading = true; back.unload(); back.load(job.item, job.opt);
        go();
    }
    // The old wallpaper stays up until the new one has a frame, so nothing flashes
    function go(): void { if (loading && back.ready && !blending) { loading = false; anim.duration = Math.max(1, ms); anim.restart(); } }
    function hurry(): void { const p = fx.p; anim.stop(); rush.from = p; rush.restart(); }
    function finish(): void {
        const old = front; front = back; back = old; old.unload(); fx.p = 0;
        if (waiting) { const j = waiting; waiting = null; begin(j); }
    }
    NumberAnimation { id: anim; target: fx; property: "p"; from: 0; to: 1; easing.type: Easing.InOutCubic; onFinished: root.finish() }
    NumberAnimation { id: rush; target: fx; property: "p"; to: 1; duration: Theme.ms(90); easing.type: Easing.OutQuad; onFinished: root.finish() }
    readonly property bool blending: anim.running || rush.running

    // The wallpaper lies further back than the windows: it goes a little way along when the workspace changes.
    // Drawn slightly larger for that, and not at all while a window covers it or on battery.
    readonly property bool deep: Theme.parallax
    readonly property real reach: deep ? Math.round(width * 0.014 * Math.min(1.2, Theme.travel)) : 0
    property real shift: deep && Number(ws) > 0 ? (2.5 - Math.min(5, Number(ws))) / 2.5 * reach : 0
    Behavior on shift { enabled: !root.full && root.deep; NumberAnimation { duration: Theme.time("workspaces", 460); easing.type: Easing.OutQuint } }
    component Slot: Content { width: root.width; height: root.height; scale: 1 + 2 * root.reach / Math.max(1, root.width); transform: Translate { x: root.shift } dpr: root.devicePixelRatio; still: !Config.c.live; hold: root.resting; onReadyChanged: if (this === root.back) root.go() }
    Slot { id: a; z: root.front === a ? 1 : 0; visible: root.front === a || root.blending || root.loading }
    Slot { id: b; z: root.front === b ? 1 : 0; visible: root.front === b || root.blending || root.loading }
    ShaderEffectSource { id: sa; sourceItem: root.blending ? root.front : null; live: true; visible: false }
    ShaderEffectSource { id: sb; sourceItem: root.blending ? root.back : null; live: true; visible: false }
    ShaderEffect {
        id: fx
        property real p: 0
        property real kind: Math.max(0, root.names.indexOf(root.kind))
        property real aspect: width / Math.max(1, height)
        property vector2d origin: Qt.vector2d(0.5, 0.5)
        property vector2d dir: Qt.vector2d(1, 0)
        property var from: sa
        property var to: sb
        anchors.fill: parent; z: 2; blending: false
        visible: root.blending
        fragmentShader: Qt.resolvedUrl("transition.frag.qsb")
    }

    // Stills of the other workspaces are decoded ahead, so switching to them is instant
    Repeater {
        model: {
            if (!Config.c.performance.preload || !Config.c.perWorkspace) return [];
            Engine.showing; const here = root.wanted;
            const near = Hyprland.workspaces.values.filter(w => w.monitor === root.hypr && w.id > 0).sort((x, y) => Math.abs(x.id - Number(root.ws)) - Math.abs(y.id - Number(root.ws)));
            return [...new Set(near.map(w => Engine.peek(root.modelData.name, String(w.id))))].filter(p => p && p !== here && Library.byPath[p]?.kind === "image").slice(0, 3);
        }
        Content { required property string modelData; visible: false; width: root.width; height: root.height; dpr: root.devicePixelRatio; Component.onCompleted: load(Library.byPath[modelData], Engine.options(modelData, root.modelData?.name ?? "")) }
    }

    // Its colours, for glass that lies on it. Moving pictures are looked at again now and then.
    Tones { id: tones; picture: root.front; monitor: root.modelData.name; w: root.width; h: root.height }
    Connections { target: root.front; function onReadyChanged() { if (root.front.ready) tones.soon(); } }
    onFrontChanged: tones.soon()
    Timer { interval: 20000; repeat: true; running: !root.resting && root.front.item !== null && root.front.item.kind !== "image"; onTriggered: tones.soon() }

    onWsChanged: update("workspace")
    Connections { target: Engine; function onRefresh(reason) { root.update(reason); } }
    Component.onCompleted: { Engine.greet(modelData.name); lastWs = ws; update("start"); }
    Component.onDestruction: Engine.report(modelData.name, null)
}
