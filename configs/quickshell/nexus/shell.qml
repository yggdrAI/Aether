//@ pragma AppId obsidian-nexus
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.core
import qs.ui
import qs.pages as P

// Obsidian Nexus: the window. It stays loaded and hidden, so that it opens at once.
ShellRoot {
    PanelWindow {
        id: win
        // Shown on the display in use: a new surface without a fixed screen goes there
        visible: N.up || body.opacity > 0
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "mono-nexus"; WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: N.up ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Binding { target: N; property: "tallScreen"; value: win.height > 1250 }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: if (N.view !== "settings") N.hide() }
        Slab {
            id: body
            readonly property real wide: N.confirm || N.job || N.card ? 740 : N.view === "ai" ? 860 : N.view === "settings" ? 940 : win.width > 2200 ? 1120 : 1000
            readonly property real tall: main.item?.implicitHeight ?? 160
            x: Math.round((win.width - width) / 2); y: Math.round(Math.max(24, Math.min(win.height * 0.17, (win.height - tall) / 2)))
            width: Math.min(win.width - 32, wide); height: Math.min(win.height - 48, tall)
            opacity: N.up ? 1 : 0
            property real lean: N.up ? 0 : 1; Behavior on lean { Ease { duration: Theme.time("launcher", N.up ? 320 : 150) } }
            scale: 1 - (Theme.style("launcher") === "scale" ? 0.045 * Theme.travel : 0) * lean; transform: Translate { y: Theme.away("launcher", Theme.style("launcher") === "rise" ? 44 : 10) * body.lean }
            Connections { target: N; function onUpChanged() { if (N.up) body.glint(); } }
            HoverHandler { onHoveredChanged: N.near = hovered; onPointChanged: N.ptr = Qt.point(point.position.x / body.width, point.position.y / body.height) }
            Behavior on opacity { NumberAnimation { duration: Theme.time("launcher", N.up ? 140 : 120); easing.type: Easing.OutCubic } } 
            Behavior on width { enabled: N.up && body.opacity > 0.9; Ease {} } Behavior on height { enabled: N.up && body.opacity > 0.9; Ease {} } Behavior on y { enabled: N.up && body.opacity > 0.9; Ease {} }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            Item {
                id: hub
                anchors.fill: parent
                Component.onCompleted: N.hub = hub
                Loader { id: main; anchors.fill: parent; focus: true; sourceComponent: N.confirm ? confirm : N.job ? job : N.card ? card : N.view === "ai" ? ai : N.view === "settings" ? settings : search; onLoaded: { if (N.up) item.grab(); appear.restart(); } NumberAnimation { id: appear; target: main; property: "opacity"; from: 0.35; to: 1; duration: C.quick } }
                Component { id: search; P.Search {} } Component { id: ai; P.Ai {} } Component { id: settings; P.Settings {} } Component { id: confirm; P.Confirm {} } Component { id: job; P.Job {} } Component { id: card; P.Card {} }
                Connections { target: N; function onFocusField() { main.item?.grab(); } }
                Keys.onPressed: e => {
                    const s = N.seqOf(e), take = f => { e.accepted = true; f(); };
                    if (N.confirm) { if (N.is(s, "close") || s === "Escape") take(() => N.dropConfirm()); else if (N.is(s, "run") || s === "Return") take(() => { if (!e.isAutoRepeat) main.item.go(); }); return; }
                    if (N.job || N.card) { if (N.is(s, "close") || s === "Escape") take(() => { N.job = null; N.card = null; N.focusField(); }); return; }
                    if (N.is(s, "settings")) return take(() => N.view === "settings" ? N.view = "search" : N.goSettings("ai"));
                    if (N.view === "settings") { if (main.item.capture(s, e)) return; if (N.is(s, "close") || s === "Escape") take(() => { N.view = "search"; }); return; }
                    if (N.is(s, "ai")) return take(() => { if (N.view === "ai") N.view = "search"; else N.goAi(N.q.replace(/^[?$>:]\s*/, ""), []); });
                    if (N.view === "ai") {
                        if (N.is(s, "close") || s === "Escape") take(() => { if (main.item.look) main.item.look = null; else if (main.item.list) main.item.list = false; else N.hide(); });
                        else if (N.is(s, "clear")) take(() => N.draft = "");
                        else if (s === "Return") take(() => { if (!e.isAutoRepeat) N.send(); });
                        return;
                    }
                    if (N.is(s, "close") || s === "Escape") take(() => { if (N.side) N.side = false; else if (N.mode === "answer") N.search(); else N.hide(); });
                    else if (N.is(s, "run") || s === "Return") take(() => { if (e.isAutoRepeat) return; if (N.side && N.detail) N.run(N.detail.actions[N.act]?.id ?? ""); else N.run(""); });
                    else if (N.is(s, "details")) take(() => N.details());
                    else if (N.is(s, "favourite")) take(() => N.star());
                    else if (N.is(s, "clear")) take(() => { N.q = ""; });
                    else if (N.is(s, "next")) take(() => N.turn(1)); else if (N.is(s, "previous")) take(() => N.turn(-1));
                    else if (N.is(s, "down") || N.is(s, "up")) take(() => { const d = N.is(s, "down") ? 1 : -1; if (N.side) { const n = N.detail?.actions?.length ?? 1; N.act = (N.act + d + n) % n; } else N.move(d); });
                    else if (s === "Right" && main.item.atEnd() && main.item.complete()) e.accepted = true;
                    else if ((s === "Right" && main.item.atEnd() || s === "Left") && !N.side && N.hop(s === "Right" ? 1 : -1)) e.accepted = true;
                    else if (s === "PageDown" || s === "PageUp") take(() => N.move(s === "PageDown" ? 4 : -4));
                    else if (s === "Backspace" && !N.q && (N.cat !== "all" || N.mode === "answer")) take(() => { if (N.cat !== "all") N.cat = "all"; else N.search(); });
                }
            }
        }
    }
}
