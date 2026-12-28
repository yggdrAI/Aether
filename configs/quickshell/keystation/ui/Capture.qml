import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.core

// Shows the keys you hold, and reports the combination. While it listens, this window asks Hyprland to
// leave shortcuts alone: they arrive here and do nothing. That ends as soon as the window loses focus.
Rectangle {
    id: root
    property bool listening: false
    property bool stay: false          // keep listening after a combination
    property var held: []              // names of modifiers
    property var shown: []             // what to draw while nothing is held: [[["Super", "K"]]]
    property string hint: "Click here, then press the keys"
    property alias blocked: inhibit.active
    signal got(string combo)
    signal cancelled()
    readonly property var names: ({ super: "Super", ctrl: "Ctrl", alt: "Alt", shift: "Shift" })
    function start(): void { held = []; listening = true; pad.forceActiveFocus(); }
    function stop(): void { listening = false; held = []; }
    function mods(m: int): var { return [["super", Qt.MetaModifier], ["ctrl", Qt.ControlModifier], ["alt", Qt.AltModifier], ["shift", Qt.ShiftModifier]].filter(x => m & x[1]).map(x => x[0]); }
    function report(m: var, key: string): void { if (!stay) stop(); Nav.keys = [...m, key].join("+"); got(Nav.keys); }
    implicitHeight: 92; radius: 16
    color: listening ? Theme.surfaceHover : Theme.surface
    border { width: listening ? 2 : 1; color: listening ? Theme.accent : Theme.border }
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    ShortcutInhibitor { id: inhibit; window: root.QsWindow.window; enabled: root.listening }
    Item {
        id: pad
        anchors.fill: parent
        onActiveFocusChanged: if (!activeFocus && root.listening) root.stop()
        readonly property var modKeys: [Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Shift, Qt.Key_AltGr]
        Keys.onPressed: e => {
            if (!root.listening) return;
            e.accepted = true;
            if (e.isAutoRepeat) return;
            const own = { [Qt.Key_Meta]: "super", [Qt.Key_Super_L]: "super", [Qt.Key_Super_R]: "super", [Qt.Key_Control]: "ctrl", [Qt.Key_Alt]: "alt", [Qt.Key_Shift]: "shift" }[e.key];
            const m = root.mods(e.modifiers);
            if (own || pad.modKeys.includes(e.key)) { root.held = own && !m.includes(own) ? ["super", "ctrl", "alt", "shift"].filter(x => x === own || m.includes(x)) : m; return; }
            if (e.key === Qt.Key_Escape && !m.length && !root.stay) { root.stop(); root.cancelled(); return; }
            const name = Store.layout[e.nativeScanCode];
            root.report(m, name ?? "code:" + e.nativeScanCode);
        }
        Keys.onReleased: e => { if (!root.listening || e.isAutoRepeat) return; e.accepted = true; const own = { [Qt.Key_Meta]: "super", [Qt.Key_Super_L]: "super", [Qt.Key_Super_R]: "super", [Qt.Key_Control]: "ctrl", [Qt.Key_Alt]: "alt", [Qt.Key_Shift]: "shift" }[e.key]; if (own) root.held = root.held.filter(x => x !== own); }
        Keys.onShortcutOverride: e => { if (root.listening) e.accepted = true; }
    }
    MouseArea {
        anchors.fill: parent; acceptedButtons: root.listening ? Qt.AllButtons : Qt.LeftButton
        onPressed: e => {
            if (!root.listening) return root.start();
            const m = root.mods(e.modifiers), b = { [Qt.LeftButton]: 272, [Qt.RightButton]: 273, [Qt.MiddleButton]: 274, [Qt.BackButton]: 275, [Qt.ForwardButton]: 276 }[e.button];
            if (b && (m.length || b > 273)) root.report(m, "mouse:" + b);
        }
        onWheel: e => { const m = root.mods(e.modifiers); if (root.listening && m.length && e.angleDelta.y) root.report(m, e.angleDelta.y > 0 ? "mouse_up" : "mouse_down"); else e.accepted = root.listening; }
    }
    Combo { anchors.centerIn: parent; size: 38; most: 3; visible: !root.listening || !root.held.length && root.stay && root.shown.length > 0; caps: root.shown }
    Row { anchors.centerIn: parent; spacing: 8; visible: root.held.length > 0; Repeater { model: root.held; KeyCap { required property string modelData; size: 38; lit: true; text: root.names[modelData] } } Label { height: 38; text: "…"; color: Theme.textFaint; font.pixelSize: 18 } }
    Label { anchors.centerIn: parent; visible: !root.held.length && (root.listening ? !(root.stay && root.shown.length) : !root.shown.length); text: root.listening ? "Press the keys now" + (root.stay ? "" : ".  Esc cancels") : root.hint; color: Theme.textMuted }
    Rectangle { visible: root.listening; x: 14; y: 14; width: 8; height: 8; radius: 4; color: Theme.accent; SequentialAnimation on opacity { running: root.listening; loops: Animation.Infinite; NumberAnimation { to: 0.25; duration: 700 } NumberAnimation { to: 1; duration: 700 } } }
}
