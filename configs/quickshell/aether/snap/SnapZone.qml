import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

// Where a dragged window will land, shown while it is held at an edge or corner
PanelWindow {
    id: root
    readonly property var boxes: ({ left: [0, 0, .5, 1], right: [.5, 0, .5, 1], max: [0, 0, 1, 1], tl: [0, 0, .5, .5], tr: [.5, 0, .5, .5], bl: [0, .5, .5, .5], br: [.5, .5, .5, .5] })
    property var box: [0, 0, 1, 1]
    readonly property bool shown: Snap.zone !== ""
    Connections { target: Snap; function onZoneChanged() { if (Snap.zone) root.box = root.boxes[Snap.zone]; } }
    Component.onCompleted: if (Snap.zone) box = boxes[Snap.zone]
    screen: Quickshell.screens.find(s => s.name === Snap.zoneMonitor) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    visible: shown || pane.opacity > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Normal // the area windows use, below the bar
    mask: Region {}
    WlrLayershell.namespace: "aether-snap-zone"
    WlrLayershell.layer: WlrLayer.Top
    Glass {
        part: "snap"
        id: pane
        property bool on: false
        Component.onCompleted: on = Qt.binding(() => root.shown)
        x: root.box[0] * root.width + 8; y: root.box[1] * root.height + 8
        width: root.box[2] * root.width - 16; height: root.box[3] * root.height - 16
        radius: 16; depth: 0
        opacity: on ? 1 : 0; scale: on ? 1 : 0.96
        Behavior on x { enabled: pane.opacity > 0.1; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        Behavior on y { enabled: pane.opacity > 0.1; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        Behavior on width { enabled: pane.opacity > 0.1; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        Behavior on height { enabled: pane.opacity > 0.1; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
    }
}
