//@ pragma AppId aether-sonora
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.core
import qs.ui
import qs.pages as P

// Aether Sonora: the studio window and the mini player. The service plays; these only show and ask.
ShellRoot {
    id: app
    property bool studio: (Quickshell.env("SONORA_VIEW") ?? "") !== "mini"
    property bool mini: (Quickshell.env("SONORA_VIEW") ?? "") === "mini"
    function done(): void { if (!studio && !mini) Qt.quit(); }
    Component.onCompleted: { const p = Quickshell.env("SONORA_PAGE") ?? ""; if (p === "settings" || Nav.pages.some(x => x[0] === p)) Nav.page = p; }
    IpcHandler {
        target: "aether-sonora"
        function open(page: string): void { app.studio = true; if (page === "settings" || Nav.pages.some(p => p[0] === page)) Nav.page = page; }
        function mini(): void { app.mini = !app.mini; app.done(); }
        function close(): void { app.studio = false; app.done(); }
        function state(): string { return JSON.stringify({ page: Nav.page, studio: app.studio, mini: app.mini, connected: S.on, spotify: S.spot, title: S.track?.title ?? null, pos: S.pos }); }
        function look(what: string, key: string, title: string): void { Nav.page = "library"; if (what === "part") { Nav.open = null; Nav.part = key; } else Nav.open = { kind: what, key, title }; }
    }
    Connections { target: S; function onBye() { Qt.quit(); } }
    onStudioChanged: S.ask("looking", { on: studio })
    Connections { target: S; function onOnChanged() { if (S.on) S.ask("looking", { on: app.studio }); } }

    LazyLoader { active: app.studio; FloatingWindow {
        id: win
        title: "Aether Sonora"; color: "transparent"; implicitWidth: 1320; implicitHeight: 840; minimumSize: Qt.size(720, 520)
        onClosed: { app.studio = false; app.done(); }
        property bool full: false
        onFullChanged: { fullscreen = full; Nav.still = false; if (full) rest.restart(); }
        onFullscreenChanged: if (fullscreen !== full) full = fullscreen
        Item {
            id: body
            anchors.fill: parent; focus: true
            readonly property bool free: !Nav.typing
            Shortcut { sequence: "Escape"; enabled: body.free; onActivated: { if (Nav.menu) Nav.menu = null; else if (win.full) win.full = false; else if (Nav.page === "library" && Nav.open) Nav.open = null; else { app.studio = false; app.done(); } } }
            Shortcut { sequence: "Space"; enabled: body.free; onActivated: S.ctl("toggle") }
            Shortcut { sequence: "Left"; enabled: body.free && S.canSeek; onActivated: S.ctl("seek", Math.max(0, S.pos - 5)) } Shortcut { sequence: "Right"; enabled: body.free && S.canSeek; onActivated: S.ctl("seek", Math.min(S.len, S.pos + 5)) }
            Shortcut { sequence: "Ctrl+Left"; onActivated: S.ctl("previous") } Shortcut { sequence: "Ctrl+Right"; onActivated: S.ctl("next") }
            Shortcut { sequences: ["F", "F11"]; enabled: body.free; onActivated: win.full = !win.full } Shortcut { sequence: "M"; enabled: body.free; onActivated: app.mini = !app.mini }
            Repeater { model: Nav.pages; Item { required property var modelData; required property int index; Shortcut { sequence: "Ctrl+" + (index + 1); onActivated: Nav.page = modelData[0] } } }
            Shortcut { sequence: "Ctrl+F"; onActivated: { if (!["library", "discover"].includes(Nav.page)) { Nav.page = "library"; } Nav.open = null; if (Nav.page === "library" && Nav.part === "lists") Nav.part = "songs"; Qt.callLater(() => { const f = body.field(page.item); f?.input.forceActiveFocus(); }); } }
            function field(i: var): var { if (!i) return null; if (i.input && i.hint?.startsWith("Search") && i.visible) return i; for (const c of i.children ?? []) { const f = field(c); if (f) return f; } return null; }
            HoverHandler { property point was; onPointChanged: { const p = point.position; if (Math.abs(p.x - was.x) + Math.abs(p.y - was.y) < 3) return; was = p; Nav.still = false; if (win.full) rest.restart(); } cursorShape: Nav.still ? Qt.BlankCursor : Qt.ArrowCursor }
            Timer { id: rest; interval: 3000; onTriggered: Nav.still = win.full && ["now", "look"].includes(Nav.page) && !Nav.menu }

            Ground { anchors.fill: parent; dense: win.full ? 1 : Math.min(1, 0.9 * Theme.knob("aether-sonora", "opacity")); deep: Nav.page === "now" || Nav.page === "look" }
            Item { id: nav; x: 34; y: 26; width: parent.width - 68; height: 40; opacity: Nav.still ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
                Row { spacing: body.width < 900 ? 16 : 26; Repeater { model: Nav.pages; T { id: nv; required property var modelData; readonly property bool on: Nav.page === modelData[0]; height: 40; text: modelData[1]; color: on ? O.ink : nm.containsMouse ? O.dim : O.faint; font { family: O.display; pixelSize: body.width < 900 ? 17 : 23; weight: Font.DemiBold; letterSpacing: -0.4 } Behavior on color { ColorAnimation { duration: Theme.ms(180) } } MouseArea { id: nm; anchors { fill: parent; margins: -6 } hoverEnabled: true; onClicked: { if (nv.on && Nav.page === "library") Nav.open = null; Nav.page = nv.modelData[0]; } } } } }
                G { anchors { right: parent.right; rightMargin: win.full ? 0 : 108 } icon: "settings"; size: 20; on: Nav.page === "settings"; fill: on; hint: ""; onClicked: Nav.page = "settings" } }
            Loader { id: page; x: 34; y: 88; width: parent.width - 58; height: parent.height - y - (strip.visible ? strip.height + 22 : 24); active: S.on && S.st !== null; sourceComponent: ({ now: pListen, library: pLibrary, spotify: pSpotify, discover: pDiscover, sound: pSound, look: pLook, settings: pSettings })[Nav.page]; onLoaded: come.restart()
                ParallelAnimation { id: come; NumberAnimation { target: page; property: "opacity"; from: 0; to: 1; duration: Theme.ms(260); easing.type: Easing.OutCubic } NumberAnimation { target: slide; property: "y"; from: 10; to: 0; duration: Theme.ms(320); easing.type: Easing.OutCubic } } transform: Translate { id: slide } }
            Component { id: pListen; P.Listen { full: win.full } } Component { id: pLibrary; P.Library {} } Component { id: pSpotify; P.Spotify {} } Component { id: pDiscover; P.Discover {} } Component { id: pSound; P.Sound {} } Component { id: pLook; P.Look { full: win.full } } Component { id: pSettings; P.Settings {} }
            Void { visible: !S.on; anchors.centerIn: parent; icon: "music_off"; title: "The music service is not running"; Btn { text: "Start it"; strong: true; onClicked: run.running = true } Process { id: run; command: ["systemctl", "--user", "start", "aether-sonora.service"] } }
            Strip { id: strip; x: 34; width: parent.width - 68; anchors { bottom: parent.bottom; bottomMargin: 6 } filled: win.full; onMini: app.mini = !app.mini; onFull: win.full = !win.full; opacity: S.track && S.on ? Nav.still ? 0 : 1 : 0 }

            MouseArea { anchors.fill: parent; visible: !!Nav.menu; acceptedButtons: Qt.AllButtons; onPressed: Nav.menu = null; onWheel: e => e.accepted = true
                Rectangle { id: mn; readonly property var items: Nav.menu?.items ?? []; width: 264; height: Math.min(fl.contentHeight + 12, body.height - 40); x: Math.max(12, Math.min(body.width - width - 12, Nav.menu?.x ?? 0)); y: Math.max(12, Math.min(body.height - height - 12, Nav.menu?.y ?? 0)); radius: 16; color: "#f516171b"; border { width: 1; color: O.ink_(0.12) }
                    Flickable { id: fl; anchors { fill: parent; margins: 6 } contentHeight: mc.height; clip: true; boundsBehavior: Flickable.StopAtBounds; Column { id: mc; width: parent.width; Repeater { model: mn.items; Rectangle { id: mi; required property var modelData; width: mc.width; height: modelData ? 34 : 9; radius: 10; color: O.ink_(mm.containsMouse && modelData ? 0.11 : 0); Rectangle { visible: !mi.modelData; y: 4; x: 8; width: parent.width - 16; height: 1; color: O.line } Icon { x: 10; height: 34; visible: !!mi.modelData?.[0]; name: mi.modelData?.[0] ?? ""; size: 17; color: O.dim } T { x: 38; width: parent.width - 48; height: 34; visible: !!mi.modelData; text: mi.modelData?.[1] ?? "" } MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: { const f = mi.modelData?.[2]; Nav.menu = null; if (f) f(); } } } } } } } }
            Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: strip.visible ? 132 : 26 } width: Math.min(nt.implicitWidth + 36, parent.width - 80); height: 40; radius: 20; color: "#f51b1c21"; border { width: 1; color: O.ink_(0.14) } visible: opacity > 0; opacity: S.note ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } } T { id: nt; anchors { fill: parent; leftMargin: 18; rightMargin: 18 } horizontalAlignment: Text.AlignHCenter; text: S.note } }
        }
    } }

    Timer { id: late; property bool gone: false; interval: 1500; running: true; onTriggered: gone = true }
    LazyLoader { active: app.mini && (S.st !== null || late.gone); FloatingWindow { id: mw; title: "Sonora mini player"; color: "transparent"; Component.onCompleted: { const z = S.conf.miniSize ?? [400, 104]; implicitWidth = z[0]; implicitHeight = z[1]; } onWidthChanged: kept.restart(); onHeightChanged: kept.restart(); Timer { id: kept; interval: 700; onTriggered: if (S.on && mw.width >= 260 && JSON.stringify(S.conf.miniSize) !== JSON.stringify([mw.width, mw.height])) S.set("miniSize", [mw.width, mw.height]) } minimumSize: Qt.size(260, 84); onClosed: { app.mini = false; app.done(); }
        Mini { anchors.fill: parent; onGrab: mw.startSystemMove(); onExpand: { app.studio = true; } onShut: { app.mini = false; app.done(); } }
        Timer { id: put; interval: 120; running: true; onTriggered: top_.go() }
        Connections { target: S; function onConfChanged() { if (top_.now !== S.conf.miniTop) top_.go(); } }
        Process { id: top_; property var now: null; function go(): void { if (S.conf.miniTop === undefined) { put.restart(); return; } now = S.conf.miniTop; command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.window.pin({ window = \"title:^(Sonora mini player)$\", action = \"" + (now ? "on" : "off") + "\" }))"]; running = true; } } } }
}
