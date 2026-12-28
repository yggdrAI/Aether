//@ pragma AppId aether-capture-pins
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.ui
// Pictures that stay above all windows. Drag to move, wheel to resize, Ctrl and wheel for how solid. Ends with the last one.
ShellRoot {
    id: root
    property var pins: []
    property int serial: 0
    function add(id: int, path: string, pw: int, ph: int): void { const s = Quickshell.screens[0], k = Math.min(1, s.width * 0.4 / pw, s.height * 0.5 / ph), n = pins.length % 8; pins = [...pins, { key: ++serial, id, path, pw, ph, x: s.width - pw * k - 40 - n * 28, y: 70 + n * 28, w: pw * k }]; }
    function close(key: int): void { pins = pins.filter(p => p.key !== key); if (!pins.length) Qt.quit(); }
    IpcHandler { target: "pins"; function add(id: int, path: string, w: int, h: int): void { root.add(id, path, w, h); } function clear(): void { Qt.quit(); } function state(): string { return JSON.stringify(root.pins.length); } }
    Component.onCompleted: { const a = (Quickshell.env("PIN_FIRST") || "").split("|"); if (a.length >= 4) add(+a[0], a.slice(3).join("|"), +a[1], +a[2]); else Qt.quit(); }
    function say(o: var): void { run.command = [Quickshell.env("CAPTURE_FRONT") || Quickshell.env("HOME") + "/.local/bin/aether-capture", "json", JSON.stringify(o)]; run.running = true; }
    Process { id: run }
    PanelWindow {
        id: w
        anchors { top: true; bottom: true; left: true; right: true } exclusionMode: ExclusionMode.Ignore; color: "transparent"; WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "aether-capture-pins"
        mask: Region { regions: r.instances }
        Variants { id: r; model: Array.from({ length: rep.count }, (x, i) => i); Region { required property int modelData; item: rep.count > modelData ? rep.itemAt(modelData) : null } }
        Item { id: all; anchors.fill: parent }
        Repeater { id: rep; model: ScriptModel { values: root.pins; objectProp: "key" }
            Rectangle { id: p; required property var modelData; x: modelData.x; y: modelData.y; width: modelData.w; height: width * modelData.ph / modelData.pw; radius: 8; color: "#0b0d10"; property real solid: 1; border { width: 1; color: O.ink_(0.22) }
                AnimatedImage { visible: /\.gif$/i.test(p.modelData.path); anchors { fill: parent; margins: 1 } source: visible ? O.url(p.modelData.path) : ""; opacity: p.solid } Image { visible: !/\.gif$/i.test(p.modelData.path); anchors { fill: parent; margins: 1 } source: visible ? O.url(p.modelData.path) : ""; opacity: p.solid; mipmap: true; asynchronous: true } opacity: solid < 1 ? 0.35 + 0.65 * solid : 1
                HoverHandler { id: h }
                MouseArea { anchors.fill: parent; property real gx; property real gy; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor; onPressed: e => { gx = e.x; gy = e.y; p.z = ++root.serial; } onPositionChanged: e => { if (!pressed) return; const a = mapToItem(all, e.x, e.y); p.x = Math.max(40 - p.width, Math.min(w.width - 40, a.x - gx)); p.y = Math.max(0, Math.min(w.height - 40, a.y - gy)); }
                    onWheel: e => { const f = e.angleDelta.y > 0 ? 1 : -1; if (e.modifiers & Qt.ControlModifier) { p.solid = Math.max(0.15, Math.min(1, p.solid + f * 0.08)); return; } const n = Math.max(80, Math.min(w.width, p.width * (f > 0 ? 1.08 : 1 / 1.08))), k = n / p.width; p.x += e.x * (1 - k); p.y += e.y * (1 - k); p.width = n; } onDoubleClicked: root.close(p.modelData.key) }
                Rectangle { visible: h.hovered || g.pressed; anchors { right: parent.right; top: parent.top; margins: 7 } width: br.width + 8; height: 36; radius: 18; color: "#e60e1114"; Row { id: br; x: 4; y: 3; spacing: 2; Btn { tall: 30; bare: true; icon: "copy"; tip: "Copy"; onClicked: root.say({ do: "copy", id: p.modelData.id }) } Btn { tall: 30; bare: true; icon: "folder-open"; tip: "Saved here"; onClicked: root.say({ do: "reveal", id: p.modelData.id }) } Btn { tall: 30; bare: true; icon: "pencil-ruler"; tip: "Edit"; onClicked: root.say({ do: "window", page: "editor", id: p.modelData.id }) } Btn { tall: 30; bare: true; icon: "x"; tip: "Unpin"; onClicked: root.close(p.modelData.key) } } }
                MouseArea { id: g; anchors { right: parent.right; bottom: parent.bottom } width: 22; height: 22; cursorShape: Qt.SizeFDiagCursor; onPositionChanged: e => { if (pressed) p.width = Math.max(80, mapToItem(p, e.x, 0).x); } Rectangle { visible: h.hovered; anchors { right: parent.right; bottom: parent.bottom; margins: 5 } width: 9; height: 9; radius: 5; color: O.ink } } } }
    }
}
