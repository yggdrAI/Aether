//@ pragma AppId obsidian-capture-live
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.core
import qs.ui

// What lies over the screen while something is counted down or recorded: the count, the toolbar, clicks, keys and drawings.
// Input passes through everywhere except on the toolbar, and while you draw. Ends with the recording.
ShellRoot {
    id: root
    readonly property bool rec: ["recording", "paused", "saving"].includes(S.phase)
    readonly property var i: S.st.info ?? ({})
    readonly property bool sys: !!i.system
    readonly property bool mic: !!i.mic
    readonly property bool sound: i.target === "audio"
    property bool seen: false
    onRecChanged: { if (rec) seen = true; watch(); }
    Connections { target: S; function onPhaseChanged() { if (S.on && S.phase === "idle") Qt.quit(); } function onOnChanged() { if (S.on && S.phase === "idle") late.start(); } function onConfChanged() { root.watch(); } }
    Timer { id: late; interval: 1500; onTriggered: if (S.phase === "idle") Qt.quit() }
    Timer { interval: 8000; running: !S.on; onTriggered: Qt.quit() }

    // Hyprland reports clicks and keys only while this asks for them
    property string asked: ""
    function watch(): void { const on = rec && !sound && S.phase !== "saving", w = on ? [S.conf.showMouse, S.conf.showClicks, S.conf.showKeys].map(x => !!x) : [false, false, false], t = w.some(x => x) ? "Capture.on(" + w.join(", ") + ")" : asked ? "Capture.off()" : ""; if (t && t !== asked) { asked = t === "Capture.off()" ? "" : t; tell.command = ["hyprctl", "eval", t]; tell.running = true; } }
    Process { id: tell }
    property real px: -99
    property real py: -99
    property var clicks: []
    property var keys: []
    property int serial: 0
    readonly property var names: { const n = { 9: "Esc", 22: "⌫", 23: "Tab", 36: "Enter", 37: "Ctrl", 50: "Shift", 62: "Shift", 64: "Alt", 65: "Space", 66: "Caps", 105: "Ctrl", 108: "AltGr", 133: "Super", 134: "Super", 111: "↑", 113: "←", 114: "→", 116: "↓", 110: "Home", 115: "End", 112: "PgUp", 117: "PgDn", 118: "Ins", 119: "Del", 107: "Print", 95: "F11", 96: "F12" }; "1234567890-=".split("").forEach((c, i) => n[10 + i] = c); "QWERTYUIOP[]".split("").forEach((c, i) => n[24 + i] = c); "ASDFGHJKL;'`".split("").forEach((c, i) => n[38 + i] = c); "\\ZXCVBNM,./".split("").forEach((c, i) => n[51 + i] = c); for (let i = 0; i < 10; i++) n[67 + i] = "F" + (i + 1); return n; }
    readonly property var mods: ["Ctrl", "Super", "Alt", "AltGr", "Shift"]
    property var down: []
    function key(code: int, on: bool): void {
        const n = names[code]; if (!n) return; if (mods.includes(n)) { down = on ? [...down.filter(d => d !== n), n] : down.filter(d => d !== n); return; } if (!on) return;
        const m = mods.filter(x => down.includes(x)), cut = m.some(x => x !== "Shift") || n.length > 1 && n !== "Space"; if ((S.conf.keysOnly ?? true) && !cut) return; if (code === 107) return;
        const last = keys[keys.length - 1]; if (!cut && last && last.typed && Date.now() - last.t < 1400) { last.text = (last.text + (n === "Space" ? "␣" : m.length ? n : n.toLowerCase())).slice(-24); last.t = Date.now(); keys = [...keys]; } else keys = [...keys.slice(-2), { id: ++serial, text: cut ? [...m, n].join(" + ") : m.length ? n : n.toLowerCase(), typed: !cut, t: Date.now() }]; fade.restart();
    }
    Timer { id: fade; interval: 1700; onTriggered: root.keys = [] }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") { root.asked = ""; root.watch(); return; } if (e.name !== "custom" || !e.data.startsWith("obsidian-capture ")) return; const a = e.data.split(" "); if (a[1] === "at") { root.px = +a[2]; root.py = +a[3]; } else if (a[1] === "click") root.clicks = [...root.clicks.slice(-5), { id: ++root.serial, kind: a[2], x: +a[3], y: +a[4] }]; else if (a[1] === "key") root.key(+a[2], a[3] === "1"); } }

    // Drawing
    property bool draw: false
    property string tool: "pen"
    property string ink: S.conf.ink ?? "#ff5a4f"
    property var marks: []
    property var draft: null
    IpcHandler { target: "live"; function state(): string { return JSON.stringify({ phase: S.phase, draw: root.draw, marks: root.marks.length, clicks: root.clicks.length, keys: root.keys.map(k => k.text), at: [root.px, root.py], wide: bar.wide, shown: bar.shown, asked: root.asked }); } function pen(on: bool): void { root.draw = on; } }

    PanelWindow {
        id: w
        screen: Quickshell.screens.find(s => s.name === (root.i.output ?? "")) ?? Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true } exclusionMode: ExclusionMode.Ignore; color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "obsidian-capture-live"; WlrLayershell.keyboardFocus: root.draw ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region { item: root.draw ? all : root.rec && bar.visible ? bar : null }
        readonly property real sx: screen?.x ?? 0
        readonly property real sy: screen?.y ?? 0
        Item { id: all; anchors.fill: parent }

        // Countdown
        Item { visible: S.st.count > 0; anchors.centerIn: parent; width: 132; height: 132; Rectangle { anchors.fill: parent; radius: 66; color: "#c80a0c0f"; border { width: 1; color: O.ink_(0.16) } } Text { id: ct; anchors.centerIn: parent; text: S.st.count ?? ""; color: O.ink; font { family: O.display; pixelSize: 62; weight: Font.Light } onTextChanged: if (!O.still) pop.restart(); NumberAnimation { id: pop; target: ct; property: "scale"; from: 1.25; to: 1; duration: O.ms(260); easing.type: Easing.OutCubic } } }
        // The edge of a recorded area, just outside it
        Rectangle { visible: !!root.i.rect && root.i.target === "region" && S.phase !== "saving"; readonly property var r: root.i.rect ?? [0, 0, 0, 0]; x: r[0] - w.sx - 2; y: r[1] - w.sy - 2; width: r[2] + 4; height: r[3] + 4; color: "transparent"; border { width: 1.5; color: S.phase === "paused" ? O.warm : S.running ? Qt.alpha(O.hot, 0.85) : O.ink_(0.7) } }

        Item { anchors.fill: parent; Repeater { model: root.marks.length; Mark { required property int index; d: root.marks[index] } } Mark { visible: !!root.draft; d: root.draft ?? ({}) } }
        MouseArea { visible: root.draw; anchors.fill: parent; cursorShape: Qt.CrossCursor; property real ax; property real ay
            onPressed: e => { ax = e.x; ay = e.y; const b = { color: root.ink, width: 5, alpha: 1 }; if (root.tool === "number") { root.marks = [...root.marks, Object.assign(b, { type: "number", n: root.marks.filter(m => m.type === "number").length + 1, x: e.x, y: e.y, size: 40 })]; return; } root.draft = Object.assign(b, root.tool === "pen" ? { type: "pen", pts: [[e.x, e.y]] } : root.tool === "arrow" ? { type: "arrow", x1: ax, y1: ay, x2: ax, y2: ay } : root.tool === "highlight" ? { type: "highlight", color: "#ffe066", x: ax, y: ay, w: 0, h: 0 } : { type: "rect", radius: 6, x: ax, y: ay, w: 0, h: 0 }); }
            onPositionChanged: e => { if (!root.draft) return; const d = Object.assign({}, root.draft); if (d.pts) { const l = d.pts[d.pts.length - 1]; if (Math.hypot(l[0] - e.x, l[1] - e.y) < 3) return; d.pts = [...d.pts, [e.x, e.y]]; } else if (d.type === "arrow") { d.x2 = e.x; d.y2 = e.y; } else { d.x = Math.min(ax, e.x); d.y = Math.min(ay, e.y); d.w = Math.abs(ax - e.x); d.h = Math.abs(ay - e.y); } root.draft = d; } onReleased: { if (root.draft) root.marks = [...root.marks, root.draft]; root.draft = null; } }
        // Pointer and clicks
        Rectangle { visible: !!S.conf.showMouse && root.rec && root.px > -90; x: root.px - w.sx - 22; y: root.py - w.sy - 22; width: 44; height: 44; radius: 22; color: Qt.alpha(S.conf.clickColor ?? "#bcd6ff", 0.24); border { width: 1; color: Qt.alpha(S.conf.clickColor ?? "#bcd6ff", 0.5) } }
        Repeater { model: root.clicks; Item { id: c; required property var modelData; x: modelData.x - w.sx; y: modelData.y - w.sy; property real t: 0; NumberAnimation on t { from: 0; to: 1; duration: O.still ? 300 : 460; easing.type: Easing.OutCubic; onFinished: root.clicks = root.clicks.filter(k => k.id !== c.modelData.id) } Repeater { model: c.modelData.kind === "right" ? 2 : 1; Rectangle { required property int index; readonly property real r: (O.still ? 20 : 8 + 20 * c.t) - index * 8; visible: r > 0; x: -r; y: -r; width: 2 * r; height: 2 * r; radius: r; color: c.modelData.kind === "middle" ? Qt.alpha(S.conf.clickColor ?? "#fff", 0.35 * (1 - c.t)) : "transparent"; border { width: 3; color: S.conf.clickColor ?? "#bcd6ff" } opacity: 1 - c.t * c.t } } } }
        // Keys
        Column { readonly property string at: S.conf.keysAt ?? "bottom"; spacing: 6; visible: !!S.conf.showKeys && root.rec; readonly property var a: root.i.target === "region" && root.i.rect ? [root.i.rect[0] - w.sx, root.i.rect[1] - w.sy, root.i.rect[2], root.i.rect[3]] : [0, 0, w.width, w.height]; readonly property bool part: root.i.target === "region"
            x: a[0] + (at === "left" ? 24 : at === "right" ? a[2] - width - 24 : (a[2] - width) / 2); y: a[1] + (at === "top" ? (part ? 20 : 64) : at === "bottom" ? a[3] - height - (part ? 20 : 150) : (a[3] - height) / 2)
            Repeater { model: root.keys; Rectangle { required property var modelData; anchors.horizontalCenter: parent.horizontalCenter; readonly property int s: S.conf.keysSize ?? 20; width: kt.implicitWidth + s * 1.4; height: s * 1.9; radius: s * 0.5; color: "#d90e1114"; border { width: 1; color: O.ink_(0.16) } Text { id: kt; anchors.centerIn: parent; text: modelData.text; color: O.ink; font { family: O.font; pixelSize: parent.s; weight: Font.DemiBold } } } } }

        // ---- the toolbar
        Rectangle {
            id: bar
            property bool wide: false
            property bool placed: false
            property bool near: true
            readonly property string mode: S.conf.toolbar ?? "auto"
            readonly property bool apart: root.i.target === "region" && !!root.i.rect && (root.i.rect[1] + root.i.rect[3] - w.sy + 70 < w.height || root.i.rect[1] - w.sy > 74)
            readonly property bool shown: mode === "always" || apart || root.sound || hov.hovered || near || wide || root.draw || S.phase !== "recording"
            visible: root.rec && mode !== "never"; width: rows.width + 16; height: rows.height + 12; radius: wide ? 20 : 24; color: "#e6101317"; border { width: 1; color: O.ink_(0.13) } opacity: shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: O.ms(260) } } Behavior on width { enabled: !O.still; NumberAnimation { duration: O.ms(200); easing.type: Easing.OutCubic } } Behavior on height { enabled: !O.still; NumberAnimation { duration: O.ms(200); easing.type: Easing.OutCubic } }
            function place(): void { if (placed || !w.width) return; const r = root.i.rect; if (root.i.target === "region" && r) { const b = r[1] - w.sy + r[3] + 14; x = Math.max(10, Math.min(w.width - width - 10, r[0] - w.sx + r[2] / 2 - width / 2)); y = b + 52 < w.height ? b : r[1] - w.sy > 74 ? r[1] - w.sy - 62 : w.height - 120; } else { x = (w.width - width) / 2; y = w.height - 142; } }
            onVisibleChanged: { place(); near = true; away.restart(); } onWidthChanged: place(); Connections { target: root; function onIChanged() { bar.place(); } }
            Timer { id: away; interval: 3500; onTriggered: bar.near = false } HoverHandler { id: hov; onHoveredChanged: { bar.near = true; away.restart(); } }
            MouseArea { anchors.fill: parent; property real gx; property real gy; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor; onPressed: e => { gx = e.x; gy = e.y; } onPositionChanged: e => { if (!pressed) return; bar.placed = true; const p = mapToItem(all, e.x, e.y); bar.x = Math.max(4, Math.min(w.width - bar.width - 4, p.x - gx)); bar.y = Math.max(4, Math.min(w.height - bar.height - 4, p.y - gy)); } }
            Column { id: rows; x: 8; y: 6; spacing: 6
                Row { spacing: 4; height: 36
                    Item { width: 24; height: 36; Rectangle { id: dot; anchors.centerIn: parent; width: 11; height: 11; radius: 6; color: S.phase === "paused" ? O.warm : O.hot; SequentialAnimation on opacity { running: S.running && bar.shown && !O.still; loops: Animation.Infinite; onRunningChanged: if (!running) dot.opacity = 1; NumberAnimation { to: 0.3; duration: 800 } NumberAnimation { to: 1; duration: 800 } } } }
                    T { height: 36; width: Math.max(48, implicitWidth); text: S.phase === "saving" ? "Saving" : O.secs(S.elapsed); font { pixelSize: 14; weight: Font.DemiBold } }
                    Meter { visible: root.sys || root.mic; y: 15; width: 46; on: bar.shown && S.running; node: root.i.mic && !(S.st.muted ?? []).includes("mic") ? Sound.node(S.conf.micDev ?? "default_input", true) : root.i.system ? Sound.node(S.conf.systemDev ?? "default_output", false) : null } Item { visible: root.sys || root.mic; width: 4; height: 1 }
                    Btn { y: 2; bare: true; icon: S.phase === "paused" ? "play" : "pause"; tip: S.phase === "paused" ? "Resume" : "Pause"; enabled: S.phase !== "saving"; onClicked: S.go({ do: "pause" }) }
                    Btn { y: 2; danger: true; icon: "circle-stop"; tip: "Stop and save"; enabled: S.phase !== "saving"; onClicked: S.go({ do: "stop" }) }
                    Btn { y: 2; bare: true; icon: !root.i.mic || (S.st.muted ?? []).includes("mic") ? "mic-off" : "mic"; tip: !root.i.mic ? "The microphone is not recorded" : (S.st.muted ?? []).includes("mic") ? "Microphone is muted" : "Microphone is recorded"; enabled: !!root.i.mic && S.running; onClicked: S.go({ do: "mute", what: "mic" }) }
                    Btn { y: 2; bare: true; icon: "chevron-down"; rotation: bar.wide ? 180 : 0; Behavior on rotation { NumberAnimation { duration: O.ms(180) } } onClicked: bar.wide = !bar.wide } }
                Column { visible: bar.wide; spacing: 8; bottomPadding: 6
                    N { x: 6; text: [root.i.w ? root.i.w + "×" + root.i.h : "", root.i.fps ? root.i.fps + " fps" : "", S.st.size > 4096 ? O.bytes(S.st.size) : "", root.i.encoder ?? ""].filter(x => x).join("  ") }
                    Row { spacing: 4; Btn { bare: true; icon: !root.i.system || (S.st.muted ?? []).includes("system") ? "volume-x" : "volume-2"; tip: root.i.system ? "System sound" : "System sound is not recorded"; enabled: !!root.i.system && S.running; onClicked: S.go({ do: "mute", what: "system" }) } Btn { bare: !on; icon: "mouse-pointer-2"; tip: "Halo around the pointer"; on: !!S.conf.showMouse; visible: !root.sound; onClicked: S.set("showMouse", !S.conf.showMouse) } Btn { bare: !on; icon: "mouse-pointer-click"; tip: "Show clicks"; on: !!S.conf.showClicks; visible: !root.sound; onClicked: S.set("showClicks", !S.conf.showClicks) } Btn { bare: !on; icon: "keyboard"; tip: "Show keys"; on: !!S.conf.showKeys; visible: !root.sound; onClicked: S.set("showKeys", !S.conf.showKeys) } Btn { bare: !on; icon: "pencil"; tip: "Draw on the screen"; on: root.draw; visible: !root.sound; onClicked: root.draw = !root.draw } Btn { bare: true; icon: "trash-2"; tip: "Throw away. Press twice"; property bool sure: false; danger: sure; onClicked: if (sure) S.go({ do: "cancel" }); else { sure = true; back.restart(); } Timer { id: back; interval: 2500; onTriggered: parent.sure = false } } }
                    Row { visible: root.draw; spacing: 4; Repeater { model: [["pen", "pencil", "Pen"], ["arrow", "arrow-up-right", "Arrow"], ["rect", "square", "Box"], ["highlight", "highlighter", "Highlight"], ["number", "hash", "Number"]]; Btn { required property var modelData; tall: 30; bare: !on; icon: modelData[1]; tip: modelData[2]; on: root.tool === modelData[0]; onClicked: root.tool = modelData[0] } } Btn { tall: 30; bare: true; icon: "undo-2"; tip: "Take the last one back"; onClicked: root.marks = root.marks.slice(0, -1) } Btn { tall: 30; bare: true; icon: "eraser"; tip: "Clear all"; onClicked: root.marks = [] } }
                    Row { visible: root.draw; spacing: 6; x: 4; Repeater { model: ["#ff5a4f", "#ffe066", "#5fd38d", "#5cc8ff", "#ffffff"]; Rectangle { id: sw; required property string modelData; width: 20; height: 20; radius: 10; color: modelData; border { width: root.ink === modelData ? 2.5 : 1; color: root.ink === modelData ? O.ink : O.ink_(0.3) } MouseArea { anchors.fill: parent; onClicked: root.ink = sw.modelData } } } }
                    T { visible: S.bad && !!S.note; width: 240; wrapMode: Text.Wrap; elide: Text.ElideNone; text: S.note; color: "#ff9388"; font.pixelSize: 12 } } } }
    }
}
