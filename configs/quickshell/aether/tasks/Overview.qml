import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

// Super+Tab: every window of this display at once, and all workspaces above them. The previews start
// where the windows are and fly back to that place, so it is clear which is which.
PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    readonly property bool open: Tasks.overview
    readonly property bool main: (Hyprland.focusedMonitor?.name ?? "") === screen.name || Quickshell.screens.length === 1
    property bool begun: false
    property real progress: 0 // of what surrounds the previews
    Behavior on progress { NumberAnimation { duration: root.begun ? Theme.slow : Theme.normal; easing.type: Easing.OutCubic } }
    onBegunChanged: progress = begun ? 1 : 0
    // Waits for the first pictures, but not for long
    Timer { id: wait; interval: 90; running: root.open && !root.begun; onTriggered: root.start() }
    function start(): void { if (open && !begun) begun = true; }
    onOpenChanged: if (!open) { actions.close(); begun = false; gone.restart(); } else gone.stop()
    Timer { id: gone; interval: Theme.normal + 30 }
    visible: open || gone.running
    onVisibleChanged: if (visible) keys.forceActiveFocus()
    Component.onCompleted: if (visible) keys.forceActiveFocus()

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open && main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property int current: Hyprland.monitors.values.find(m => m.name === screen.name)?.activeWorkspace?.id ?? 1
    readonly property int shownNext: typeof Tasks.landing === "number" ? Tasks.landing : current // on this display after closing
    // This workspace first, then the others in order; within one by last use
    readonly property var windows: Tasks.windows.filter(t => Tasks.screenOf(t) === screen.name || (main && !Quickshell.screens.some(s => s.name === Tasks.screenOf(t))))
        .map((t, i) => ({ t, i, h: Tasks.home(t), m: Tasks.minimised(t) }))
        .sort((a, b) => (b.h === current) - (a.h === current) || a.m - b.m || (typeof a.h === "number" ? a.h : 999) - (typeof b.h === "number" ? b.h : 999) || a.i - b.i).map(o => o.t)
    readonly property real top: strip.y + strip.height + 26
    readonly property var pack: Tasks.pack(windows.map(t => Tasks.aspect(t)), width - 120, height - top - 40, 34, 34, Math.min(height * 0.52, 560))
    readonly property int chosen: windows.findIndex(t => t.address === Tasks.selected)

    function pick(t: var): void { Tasks.selected = t?.address ?? ""; }
    function go(dx: int, dy: int): void { // to the nearest preview in that direction
        const at = pack.at, c = at[chosen]; if (!c) return pick(windows[0]);
        const mx = a => a.x + a.w / 2, my = a => a.y + a.h / 2; let best = -1, least = 1e9;
        at.forEach((a, i) => { if (i === chosen) return; const x = mx(a) - mx(c), y = my(a) - my(c), along = dx ? x * dx : y * dy, off = Math.abs(dx ? y : x); if (along < 8 || (dx && off > c.h / 2)) return; const d = along + off * 2; if (d < least) { least = d; best = i; } });
        if (best >= 0) pick(windows[best]);
        else if (dx) { const i = chosen + dx; if (windows[i]) pick(windows[i]); }
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            const t = root.windows[root.chosen];
            e.accepted = true;
            if (actions.open && e.key === Qt.Key_Escape) actions.close();
            else if (e.key === Qt.Key_Escape) Tasks.leave(null);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (t) Tasks.leave(t); }
            else if (e.key === Qt.Key_Left) root.go(-1, 0); else if (e.key === Qt.Key_Right) root.go(1, 0);
            else if (e.key === Qt.Key_Up) root.go(0, -1); else if (e.key === Qt.Key_Down) root.go(0, 1);
            else if ((e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) && root.windows.length) root.pick(root.windows[(root.chosen + (e.key === Qt.Key_Tab ? 1 : -1) + root.windows.length) % root.windows.length]);
            else if (e.key === Qt.Key_Delete) { if (t) { root.pick(root.windows[root.chosen + 1] ?? root.windows[root.chosen - 1]); Tasks.shut(t); } }
            else if (e.key === Qt.Key_Menu && t) { const a = root.pack.at[root.chosen]; actions.popup(t, a.x + 60 + a.w / 2, a.y + root.top + a.h / 2); }
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9 && e.modifiers === Qt.NoModifier) Tasks.visit(e.key - Qt.Key_0);
            else e.accepted = false;
        }
    }

    Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.inverse, 0.68) } // keeps bright windows behind it quiet
    Glass { part: "overview"; anchors { fill: parent; margins: -2 } radius: 0; depth: 0; wall: true }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: Tasks.leave(null) }

    // ---- workspaces
    Flickable {
        id: strip
        y: 26 - (1 - root.progress) * 20; height: spaces.tall + 32; opacity: root.progress
        width: Math.min(root.width - 80, row.width); anchors.horizontalCenter: parent.horizontalCenter
        contentWidth: row.width; boundsBehavior: Flickable.StopAtBounds; interactive: contentWidth > width; clip: interactive
        Row {
            id: row
            spacing: 14
            Repeater {
                id: spaces
                readonly property var ids: { const s = new Set([1, 2, 3]); for (const w of Hyprland.workspaces.values) if (w.id > 0) s.add(w.id); let n = 1; while (s.has(n)) n++; return [...[...s].sort((a, b) => a - b), n]; } // a new one last
                model: ScriptModel { values: spaces.ids }
                // As large as fits, so that all of them are there at once
                readonly property real tall: Math.max(46, Math.min(96, (root.width - 100 - (ids.length - 1) * 14) / (ids.length * 1.78)))
                Item {
                    id: space
                    required property int modelData
                    readonly property var ws: Hyprland.workspaces.values.find(w => w.id === modelData) ?? null
                    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === (ws?.monitor?.name ?? root.screen.name)) ?? null
                    readonly property bool active: ws !== null && Hyprland.monitors.values.some(m => m.activeWorkspace?.id === modelData)
                    readonly property var inside: Tasks.windows.filter(t => Tasks.home(t) === modelData)
                    readonly property bool blank: ws === null && inside.length === 0 && modelData > 3
                    readonly property bool target: flight.tile !== null && flight.space === modelData
                    readonly property real mw: (monitor?.width ?? 1920) / (monitor?.scale || 1)
                    readonly property real mh: (monitor?.height ?? 1080) / (monitor?.scale || 1)
                    width: Math.round(spaces.tall * Math.max(0.6, Math.min(1.78, mw / mh))); height: spaces.tall + 28
                    Rectangle {
                        id: board
                        width: parent.width; height: spaces.tall; radius: 12; clip: true
                        color: space.target ? Theme.surfaceActive : spot.containsMouse ? Theme.surfaceHover : Theme.surface
                        scale: space.target ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Repeater { // the last used one on top; pictures are the small ones already taken
                            model: ScriptModel { values: [...space.inside].filter(t => !Tasks.minimised(t)).reverse(); objectProp: "address" }
                            Rectangle {
                                id: mini
                                required property var modelData
                                readonly property var r: Tasks.rect(modelData) ?? { x: 0, y: 0, w: 960, h: 600 }
                                readonly property real f: board.width / space.mw
                                readonly property string icon: Tasks.entry(modelData)?.icon ?? modelData.wayland?.appId ?? ""
                                x: Math.max(3, Math.min(board.width - 12, (r.x - (space.monitor?.x ?? 0)) * f)); y: Math.max(3, Math.min(board.height - 12, (r.y - (space.monitor?.y ?? 0)) * f))
                                width: Math.max(9, Math.min(board.width - 3 - x, r.w * f)); height: Math.max(9, Math.min(board.height - 3 - y, r.h * f))
                                radius: 5; clip: true; color: Qt.tint(Theme.inverse, Theme.surfaceHover); border { width: 1; color: Theme.border }
                                Image { anchors { fill: parent; margins: 1 } source: Tasks.thumb(mini.modelData.address); cache: false; smooth: true; mipmap: true; asynchronous: true }
                                AppIcon { anchors.centerIn: parent; implicitSize: Math.min(20, parent.height * 0.6); icon: mini.icon }
                            }
                        }
                        Icon { anchors.centerIn: parent; visible: space.blank; name: "add"; size: 24; color: Theme.textMuted }
                    }
                    Rectangle { anchors.fill: board; scale: board.scale; radius: 12; color: "transparent"; border { width: space.active || space.target ? 2 : 1; color: space.active || space.target ? Theme.accent : Theme.border } }
                    Label {
                        y: spaces.tall + 5; height: 20; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: space.active ? Theme.text : Theme.textMuted
                        readonly property int hidden: space.inside.filter(t => Tasks.minimised(t)).length
                        text: space.blank ? "New" : `${space.modelData}` + (Quickshell.screens.length > 1 && space.ws ? `  ·  ${space.ws.monitor?.name ?? ""}` : "") + (hidden ? `  ·  ${hidden} minimised` : "")
                    }
                    MouseArea { id: spot; anchors.fill: parent; hoverEnabled: true; onClicked: Tasks.visit(space.modelData) }
                }
            }
        }
    }

    // ---- windows
    Label { anchors.centerIn: parent; visible: !root.windows.length; opacity: root.progress; text: "No open windows"; font.pixelSize: 15; color: Theme.textMuted }
    Item {
        id: field
        anchors.fill: parent; enabled: !actions.open
        Repeater {
            id: tiles
            model: ScriptModel { values: root.windows; objectProp: "address" }
            Tile {
                id: tile
                required property var modelData
                required property int index
                readonly property var at: root.pack.at[index] ?? { x: 0, y: 0, w: 160, h: 100 }
                readonly property string address: modelData.address
                readonly property var real_: Tasks.rect(modelData)
                readonly property var goal: ({ x: at.x + 60, y: at.y + root.top, w: at.w })
                // Where the window itself is, if it can be seen on this display when the overview is not there
                function own(space: int): var { const r = real_; return r && !minimised && Tasks.home(modelData) === space ? { x: r.x - root.screen.x, y: r.y - root.screen.y, w: r.w } : null; }
                toplevel: modelData
                running: root.open; selected: Tasks.selected === address
                dress: root.progress; there: true
                width: at.w; height: at.h; transformOrigin: Item.TopLeft
                // "a" to "b": flying is only a matter of place and scale, so the preview keeps its size
                property var a: null
                property var b: null
                property real t: 1
                property bool lost: false // has no place to fly from or to: fades instead
                property bool placed: false
                readonly property var p: b ? { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, w: a.w + (b.w - a.w) * t } : goal
                x: flight.tile === tile ? flight.x : p.x; y: flight.tile === tile ? flight.y : p.y
                scale: flight.tile === tile ? flight.scale_ : p.w / Math.max(1, width)
                opacity: lost ? root.progress : 1
                z: flight.tile === tile ? 1000 : !settled ? 500 - (Tasks.info[address]?.rank ?? 400) + (selected && !root.open ? 1000 : 0) : 0
                readonly property bool settled: t === 1 && root.begun
                NumberAnimation { id: fly; target: tile; property: "t"; from: 0; to: 1; duration: root.open ? Theme.slow : Theme.normal; easing.type: root.open ? Easing.BezierSpline : Easing.OutCubic; easing.bezierCurve: Theme.easeOut }
                function to(next: var): void { const now = b ? p : goal; a = now; b = next; fly.restart(); }
                Component.onCompleted: { const o = root.begun ? null : own(root.current); lost = !o; a = o ?? goal; b = a; t = 1; placed = true; if (root.begun) lost = false; }
                onGoalChanged: if (placed && root.begun) to(goal)
                Connections {
                    target: root
                    function onBegunChanged(): void {
                        if (root.begun) { if (tile.lost) { tile.a = tile.b = tile.goal; } else tile.to(tile.goal); }
                        else { const o = tile.own(root.shownNext) ?? (tile.selected && Tasks.landing !== null && tile.real_ ? { x: tile.real_.x - root.screen.x, y: tile.real_.y - root.screen.y, w: tile.real_.w } : null); if (o) { tile.lost = false; tile.to(o); } else tile.lost = true; }
                    }
                }
                onPointed: root.pick(modelData)
                onChosen: if (!flight.tile) Tasks.leave(modelData)
                onMenu: (x, y) => { root.pick(modelData); actions.popup(modelData, tile.x + x, tile.y + y); }
                DragHandler { // onto a workspace
                    target: null; dragThreshold: 12; enabled: root.begun
                    onActiveChanged: active ? flight.begin(tile, centroid) : flight.end()
                    onCentroidChanged: if (active) flight.follow(centroid.scenePosition)
                }
            }
        }
    }
    QtObject {
        id: flight
        property var tile: null
        property real x: 0
        property real y: 0
        property real scale_: 1
        property real fx: 0.5
        property real fy: 0.5
        property int space: -1
        function begin(t: var, c: var): void { fx = c.pressPosition.x / t.width; fy = c.pressPosition.y / t.height; actions.close(); tile = t; small.restart(); follow(c.scenePosition); }
        property NumberAnimation small: NumberAnimation { target: flight; property: "scale_"; from: 1; to: Math.min(1, 150 / (flight.tile?.width ?? 150)); duration: Theme.normal; easing.type: Easing.OutCubic; onRunningChanged: flight.again() }
        property point last
        onScale_Changed: again()
        function again(): void { if (tile) follow(last); }
        function follow(s: point): void {
            if (!tile) return;
            last = s; x = s.x - tile.width * scale_ * fx; y = s.y - tile.height * scale_ * fy;
            space = -1;
            const p = row.mapFromItem(null, s.x, s.y);
            if (p.y > -30 && p.y < strip.height + 6) for (let i = 0; i < spaces.count; i++) { const c = spaces.itemAt(i); if (c && p.x >= c.x - 7 && p.x < c.x + c.width + 7) space = c.modelData; }
        }
        function end(): void {
            const t = tile, to = space; if (!t) return;
            t.a = t.b = { x, y, w: t.width * scale_ }; t.t = 1; tile = null; space = -1;
            if (to > 0 && to !== Tasks.home(t.modelData)) Tasks.send(t.modelData, to);
            t.to(t.goal);
        }
    }
    WindowMenu { id: actions; onActed: what => { if (what === "focus") Tasks.leave(shown); else if (what === "maximise") { Tasks.landing = Tasks.home(shown); Tasks.selected = shown.address; Tasks.overview = false; } } }
}
