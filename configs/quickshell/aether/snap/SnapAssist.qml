import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

// After a snap: offers the other open windows for the zones that are still empty
PanelWindow {
    id: root
    readonly property var job: Snap.assist
    property var zones: []
    // Everything that isn't already in this arrangement: here, on other workspaces, or minimised
    readonly property var windows: !job ? [] : Hyprland.toplevels.values.filter(w => w.wayland && w.workspace && !job.inside.includes(w.address))
    readonly property bool open: job !== null && windows.length > 0
    onOpenChanged: if (open) keys.forceActiveFocus()
    onJobChanged: { if (job) zones = job.zones; if (job && !windows.length) Qt.callLater(() => { Snap.assist = null; }); }
    Component.onCompleted: if (job) zones = job.zones
    screen: Quickshell.screens.find(s => s.name === job?.monitor) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    visible: open || stage.opacity > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-snap-assist"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: root.open ? stage : null }
    Item {
        id: stage
        anchors.fill: parent
        property bool on: false
        Component.onCompleted: on = Qt.binding(() => root.open)
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Item { id: keys; focus: true; Keys.onEscapePressed: Snap.assist = null }
        MouseArea { anchors.fill: parent; onClicked: Snap.assist = null }
        Repeater {
            model: root.zones
            Glass {
                part: "snap"
                id: pane
                required property var modelData
                required property int index
                readonly property bool first: index === 0 // one zone at a time offers windows
                x: modelData.x - (root.screen?.x ?? 0) ; y: modelData.y - (root.screen?.y ?? 0)
                width: modelData.w; height: modelData.h
                radius: 16; depth: 0; opacity: first ? 1 : 0.55
                Flickable {
                    visible: pane.first
                    anchors { fill: parent; margins: 20 }
                    contentHeight: Math.max(height, flow.height); clip: true; boundsBehavior: Flickable.StopAtBounds
                    Flow {
                        id: flow
                        readonly property int per: Math.max(1, Math.min(root.windows.length, Math.floor((parent.width + 12) / 212)))
                        width: per * 212 - 12
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Math.max(0, (parent.height - height) / 2)
                        spacing: 12
                        Repeater {
                            model: pane.first ? listing.values : []
                            WindowCard { required property var modelData; toplevel: modelData; actions: false; running: root.open; onChosen: Snap.fill("0x" + modelData.address, pane.modelData.index) }
                        }
                    }
                }
            }
        }
        QtObject { id: listing; readonly property var values: root.windows }
    }
}
