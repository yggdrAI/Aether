import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// Base for keyboard-driven panels: focus, click-outside and Escape to close
PanelWindow {
    id: root
    required property string name
    property list<var> companions: []
    property bool exclusiveKeys: true
    // Panels are built on demand; "ready" lets the opening animation play on first build
    property bool ready: false
    Component.onCompleted: ready = true
    readonly property bool open: ready && Ui.panel === name
    property string kind: name === "launcher" ? "launcher" : name === "center" || name === "control" ? "panels" : "menus"
    property int enter: 340
    property int leave: 200
    property real progress: open ? 1 : 0
    readonly property real away: Theme.away(kind, 1 - progress)
    readonly property real trail: Theme.stagger ? away : 0 // for what comes a little after the rest, see Wave.qml
    Behavior on progress { NumberAnimation { duration: Theme.time(root.kind, root.open ? root.enter : root.leave); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut } }
    visible: open || progress > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-" + name
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !open ? WlrKeyboardFocus.None : exclusiveKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    HyprlandFocusGrab { active: root.open; windows: [root, ...root.companions]; onCleared: if (root.open) Ui.close() }
}
