import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.components

// One window travelling between its place and its icon in the dock
PanelWindow {
    id: root
    required property var modelData
    property var docks: []
    signal done()
    readonly property bool out: modelData.way === "out"
    screen: modelData.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"; mask: Region {}
    WlrLayershell.namespace: "aether-ghost"; WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    function say(what: string): void { Hyprland.dispatch(`function() AetherMotion.${what}("0x${modelData.address}") end`); }

    readonly property real goal: docks.find(d => d.screen?.name === screen?.name)?.spot(modelData.top) ?? width / 2
    property real p: out ? 0 : 1 // 0 at its place, 1 in the dock
    readonly property real size: 1 + (44 / Math.max(modelData.w, modelData.h) - 1) * p
    Item {
        id: body
        readonly property var d: root.modelData
        width: d.w; height: d.h
        // Sideways it is ahead of the way down, so the path bends towards the icon
        x: d.x + (root.goal - d.x - d.w / 2) * Math.pow(root.p, 0.82)
        y: d.y + (root.height - 34 - d.y - d.h / 2) * Math.pow(root.p, 1.18)
        scale: root.size
        opacity: shot.hasContent ? Math.min(1, (1 - root.p) * 2.6) : 0
        ClippingRectangle {
            anchors.fill: parent; radius: 18; color: "transparent"
            ScreencopyView { id: shot; anchors.fill: parent; captureSource: root.modelData.top?.wayland ?? null; onHasContentChanged: if (hasContent) first.start() }
        }
    }
    FrameAnimation { id: first; property int n: 0; onTriggered: if (++n >= 2) { stop(); root.say(root.out ? "gone" : "flying"); fly.start(); } } // it has really been drawn once
    NumberAnimation {
        id: fly
        target: root; property: "p"; to: root.out ? 1 : 0; duration: Theme.ms(root.out ? 300 : 320)
        easing { type: Easing.BezierSpline; bezierCurve: root.out ? [0.45, 0, 0.35, 1, 1, 1] : [0.2, 0.7, 0.2, 1, 1, 1] }
        onFinished: { if (root.out) return root.done(); root.say("arrived"); bye.start(); }
    }
    Timer { id: bye; interval: 50; onTriggered: root.done() } // the window is drawn under it before it goes
    Timer { interval: 1500; running: true; onTriggered: root.done() }
}
