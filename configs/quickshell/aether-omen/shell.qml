//@ pragma AppId aether-omen
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.components
import qs.core
import qs.ui
import qs.pages as P

// Aether Omen: the window. It only shows and asks; `aether-omen daemon` reads the hardware and makes the changes.
ShellRoot {
    IpcHandler {
        target: "aether-omen"
        function open(page: string): void { if (page === "compact") D.set("compact", true); else if (Nav.known(page)) { Nav.go(page); if (D.compact) D.set("compact", false); } }
        function tab(page: string, part: string): void { Nav.go(page, part); }
        function close(): void { Qt.quit(); }
        function state(): string { return JSON.stringify({ page: Nav.page, part: Nav.part, connected: D.on, compact: D.compact, shown: D.shown, front: D.front, moving: D.moving, fine: D.fine.length, coarse: D.coarse.length, longer: D.longer.length, procs: D.procs.rows.length, question: D.question?.title ?? "" }); }
    }
    FloatingWindow {
        id: win
        title: "Aether Omen"; color: "transparent"
        implicitWidth: 1420; implicitHeight: 900; minimumSize: Qt.size(400, 300)
        onClosed: Qt.quit()
        property bool placed: false
        function first(): void { if (placed || !D.live) return; placed = true; const p = Quickshell.env("OMEN_PAGE") || D.conf.landing || "overview"; if (Nav.known(p)) Nav.go(p); }
        Connections { target: D; function onLiveChanged() { win.first(); } function onOnChanged() { win.first(); } }
        // On another workspace, or put away: the service sends nothing and nothing moves
        readonly property var top: Hyprland.toplevels.values.find(t => t.wayland?.appId === "aether-omen" || t.lastIpcObject?.class === "aether-omen") ?? null
        readonly property bool seen: visible && (top === null || !top.workspace || top.workspace.active)
        onSeenChanged: D.shown = seen
        Connections { target: Hyprland; function onRawEvent(e) { if (["workspacev2", "focusedmonv2", "movewindowv2", "openwindow", "moveworkspacev2", "activespecialv2", "createworkspacev2"].includes(e.name)) where.restart(); } }
        Timer { id: where; interval: 120; running: true; onTriggered: { Hyprland.refreshMonitors(); Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels(); } }
        Rectangle {
            id: body
            anchors.fill: parent; focus: true
            readonly property bool active: Window.active
            onActiveChanged: D.front = active
            readonly property real dense: Math.min(1, (D.conf.glass ?? 0.86) * Theme.knob("aether-omen", "opacity"))
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.04, 0.05, 0.062, body.dense) } GradientStop { position: 0.45; color: Qt.rgba(0.022, 0.027, 0.034, body.dense) } GradientStop { position: 1; color: Qt.rgba(0.012, 0.014, 0.018, body.dense) } }
            Field { anchors.fill: parent }
            Shortcut { sequence: "Escape"; onActivated: if (D.question) D.question = null; else if (win.fullscreen) win.fullscreen = false; else Qt.quit() }
            Shortcut { sequence: "Ctrl+M"; onActivated: D.set("compact", !D.compact) }
            Shortcut { sequence: "F11"; onActivated: win.fullscreen = !win.fullscreen }
            Shortcut { sequence: "Ctrl+D"; onActivated: D.set("detailed", !D.detailed) }
            Shortcut { sequence: "Ctrl+Tab"; onActivated: Nav.step(1) }
            Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: Nav.step(-1) }
            Repeater { model: 9; Item { required property int index; Shortcut { sequence: "Ctrl+" + (index + 1); onActivated: Nav.go(Nav.pages[index][0]) } } }
            Loader { anchors.fill: parent; sourceComponent: !D.on ? off : D.live === null ? wait : D.compact || body.width < 720 ? small : full }

            Component { id: off; Item { Column { anchors.centerIn: parent; spacing: 12; Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "sensors_off"; size: 40; color: O.dim } T { anchors.horizontalCenter: parent.horizontalCenter; text: "The monitoring service is not running"; font.pixelSize: 15 } Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Start it"; strong: true; onClicked: start.running = true } Process { id: start; command: ["systemctl", "--user", "start", "aether-omen.service"] } } } }
            Component { id: wait; Item { Ring { anchors.centerIn: parent; width: 60; height: 60; thick: 2; gap: 270; value: 1; NumberAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite } } M { anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: 54 } text: "First reading" } } }

            Component { id: full; Item {
                id: f
                readonly property bool slim: width < 1120
                readonly property real nw: slim ? 64 : 216
                Column { visible: !f.slim; x: 24; y: 20; T { text: "Aether Omen"; font { family: O.display; pixelSize: 19; weight: Font.DemiBold } } T { width: 170; height: 20; text: D.named(D.profile.id) + (D.profile.over === "game" ? ", for a game" : D.profile.over ? ", automatic" : ""); color: O.dim; font.pixelSize: 12 } }
                Flickable { y: f.slim ? 16 : 82; width: f.nw; height: parent.height - y - 12; contentHeight: nav.height; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Rectangle { x: 12; width: f.nw - 24; height: 34; radius: 17; color: O.ink_(0.11); y: { const i = Nav.pages.findIndex(p => p[0] === Nav.page); let y = 0; for (let k = 0; k < i; k++) y += 36 + (nav.gaps.includes(Nav.pages[k + 1][0]) ? 12 : 0); return y; } Behavior on y { enabled: !O.still; NumberAnimation { duration: Theme.ms(320); easing.type: Easing.OutQuint } } }
                    Column { id: nav; x: 12; width: f.nw - 24; spacing: 2; readonly property var gaps: ["memory", "startup", "replay", "settings"]
                        Repeater { model: Nav.pages; Item { id: e; required property var modelData; readonly property bool on: modelData[0] === Nav.page; readonly property real gap: nav.gaps.includes(modelData[0]) ? 12 : 0; width: nav.width; height: 34 + gap
                            Icon { x: f.slim ? (nav.width - 18) / 2 : 14; y: e.gap; height: 34; name: e.modelData[1]; size: 18; fill: e.on ? 1 : 0; color: e.on || hm.containsMouse ? O.ink : O.dim } T { visible: !f.slim; x: 44; y: e.gap; width: parent.width - 58; height: 34; text: e.modelData[2]; color: e.on || hm.containsMouse ? O.ink : O.dim; Behavior on color { ColorAnimation { duration: Theme.ms(140) } } }
                            Rectangle { visible: e.modelData[0] === "performance" && D.alerts.some(a => ["cpu", "nv", "ssd"].includes(a.id)) || e.modelData[0] === "replay" && !!D.rec || e.modelData[0] === "bench" && !!D.busy; anchors { right: parent.right; rightMargin: 12 } y: e.gap + 14; width: 6; height: 6; radius: 3; color: e.modelData[0] === "bench" ? O.acc : O.hot }
                            MouseArea { id: hm; y: e.gap; width: parent.width; height: 34; hoverEnabled: true; onClicked: Nav.go(e.modelData[0]) }
                            Rectangle { visible: f.slim && hm.containsMouse; parent: f; z: 50; x: f.nw + 4; y: e.mapToItem(f, 0, 0).y + e.gap + 3 + (hm.containsMouse ? 0 : 1); width: tipt.implicitWidth + 24; height: 28; radius: 14; color: "#f51a1d22"; T { id: tipt; x: 12; height: 28; text: e.modelData[2]; font.pixelSize: 12 } } } } } }
                Item { id: head; x: f.nw + 20; y: 16; width: parent.width - x - 14; height: 36
                    Profiles { names: head.width > 1080 && D.profiles.length < 6 }
                    Row { anchors { right: parent.right; rightMargin: win.fullscreen ? 0 : 112 } spacing: 8
                        Btn { visible: !!D.rec; y: 2; icon: "fiber_manual_record"; danger: true; text: D.rec ? O.secs((D.live?.t ?? 0) - D.rec.start) : ""; onClicked: Nav.go("replay") }
                        Pick { y: 3; options: head.width > 780 ? [[60, "1 min"], [300, "5 min"], [900, "15 min"], [3600, "1 h"], [86400, "24 h"]] : [[60, "1m"], [300, "5m"], [3600, "1h"]]; value: D.window; onPicked: v => D.set("window", v) }
                        Btn { y: 2; icon: "data_object"; on: D.detailed; onClicked: D.set("detailed", !D.detailed) } Btn { y: 2; icon: win.fullscreen ? "fullscreen_exit" : "fullscreen"; onClicked: win.fullscreen = !win.fullscreen } Btn { y: 2; icon: "picture_in_picture_alt"; onClicked: D.set("compact", true) } } }
                Rectangle { id: bar; visible: D.alerts.length > 0; x: f.nw + 20; y: 62; width: parent.width - x - 20; height: visible ? 36 : 0; radius: 18; color: Qt.alpha(O.hot, 0.14); Icon { x: 13; height: 36; name: "warning"; size: 18; color: O.hot } T { x: 40; width: parent.width - 54; height: 36; text: D.alerts.map(a => a.title + ". " + a.body).join("   ") } }
                Loader { id: page; x: f.nw + 20; y: bar.visible ? 110 : 66; width: parent.width - x - 10; height: parent.height - y; focus: true; transform: Translate { id: slide }
                    source: "pages/" + ({ overview: "Overview", optimize: "Optimize", apps: "Apps", processes: "Processes", performance: "Performance", gpu: "GpuLab", memory: "Memory", storage: "Storage", network: "Network", battery: "Battery", startup: "Startup", services: "Services", diagnostics: "Diagnostics", profiles: "ProfilesPage", replay: "Replay", overlay: "OverlayPage", bench: "Bench", hologram: "Hologram", settings: "Settings" })[Nav.page] + ".qml"
                    onLoaded: if (!O.still) appear.restart(); ParallelAnimation { id: appear; NumberAnimation { target: page; property: "opacity"; from: 0; to: 1; duration: Theme.ms(320); easing.type: Easing.OutCubic } NumberAnimation { target: slide; property: "y"; from: 14; to: 0; duration: Theme.ms(420); easing.type: Easing.OutQuint } } }
            } }

            Component { id: small; Item {
                id: sm; readonly property real half: (width - 42) / 2
                T { x: 18; y: 14; text: D.named(D.profile.id); font { family: O.display; pixelSize: 17; weight: Font.DemiBold } } M { x: 18; y: 37; text: (D.bat.plugged ? "Plugged in, " : "On battery, ") + O.n(D.bat.percent, 0) + " %" + (D.play?.fps ? "   " + O.n(D.play.fps, 0) + " fps" : "") }
                component Mini: Panel { id: mi; property var v: null; property string u: "%"; property string sub: ""; property string line: ""; property real max: 100; property color c: O.ink; width: sm.half; height: 146; Num { value: mi.v; unit: mi.u; size: 30; color: mi.c } M { y: 40; width: parent.width; text: mi.sub } Graph { y: 60; width: parent.width; height: 20; bare: true; secs: 60; to: mi.max; lines: [[mi.line, "", O.acc]]; opacity: 0.8 } }
                Grid { x: 14; y: 66; columns: 2; spacing: 14
                    Mini { title: "Processor"; v: D.cpu.util ?? null; sub: O.n(D.cpu.temp, 0) + " °C, " + O.n(D.cpu.watts, 0) + " W"; line: "cpu"; c: O.heat(D.cpu.temp, D.conf.cpuMax ?? 98) }
                    Mini { title: "RTX"; v: D.nv.util ?? null; sub: D.nv.state === "active" ? O.n(D.nv.temp, 0) + " °C, " + O.n(D.nv.watts, 0) + " W" : "Asleep"; line: "nv"; c: O.heat(D.nv.temp, D.conf.nvMax ?? 85) }
                    Mini { title: "Memory"; v: D.mem.util ?? null; sub: O.gib(D.mem.used) + " GiB in use"; line: "mem" }
                    Mini { title: "Fans"; v: D.fans.length ? Math.max(...D.fans.map(f => f ?? 0)) : null; u: "rpm"; sub: "SSD " + O.n(D.disk.temp, 0) + " °C"; line: "fan1"; max: 6000 } }
                Row { x: 14; y: 66 + 306 + 14; spacing: 8; Profiles { names: false } Btn { y: 2; icon: "open_in_full"; onClicked: D.set("compact", false) } }
            } }
            Rectangle { visible: D.note !== ""; z: 950; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 } width: Math.min(parent.width - 40, nt.implicitWidth + 32); height: 38; radius: 19; color: "#f51a1d22"; T { id: nt; anchors.centerIn: parent; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; text: D.note } }
            Confirm {}
        }
        // The window takes the size that fits the view
        Connections { target: D; function onCompactChanged() { fit.restart(); } }
        Timer { id: fit; interval: 60; onTriggered: { win.fullscreen = false; size.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.window.resize({ window = \"class:^(aether-omen)$\", x = " + (D.compact ? 460 : 1420) + ", y = " + (D.compact ? 444 : 900) + " }))"]; size.running = true; } }
        Process { id: size }
    }
}
