import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services

PanelWindow {
    id: root
    visible: Notifs.toasts.length > 0 || list.count > 0
    anchors { top: true; right: true }
    margins { top: 38; right: 0 }
    implicitWidth: 388; implicitHeight: 620
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-toasts"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: area }
    Item { id: area; width: parent.width; height: Math.min(parent.height, list.contentHeight + 8) }
    ListView {
        id: list
        anchors { fill: parent; margins: 8; leftMargin: 20 }
        spacing: 8; interactive: false
        model: ScriptModel { values: Notifs.toasts; objectProp: "key" }
        readonly property bool slides: Theme.style("notices") === "slide"
        add: Transition { NumberAnimation { property: "x"; from: list.slides ? 380 * Math.min(1, Theme.travel) : 0; to: 0; duration: Theme.time("notices", 360); easing.type: Easing.OutQuint } NumberAnimation { property: "scale"; from: 1 - Theme.away("notices", 0.05); to: 1; duration: Theme.time("notices", 360); easing.type: Easing.OutQuint } NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.time("notices", 200) } }
        remove: Transition { NumberAnimation { property: "x"; to: list.slides ? 380 * Math.min(1, Theme.travel) : 0; duration: Theme.time("notices", 210); easing.type: Easing.InQuad } NumberAnimation { property: "opacity"; to: 0; duration: Theme.time("notices", 190) } }
        displaced: Transition { NumberAnimation { property: "y"; duration: Theme.time("notices", 340); easing.type: Easing.OutQuint } NumberAnimation { properties: "x"; to: 0; duration: Theme.fast } NumberAnimation { property: "scale"; to: 1; duration: Theme.fast } NumberAnimation { property: "opacity"; to: 1; duration: Theme.fast } }
        delegate: NotifCard {
            id: card
            required property var modelData
            entry: modelData
            toast: true
            width: list.width
            Timer { running: card.entry && card.entry.seconds > 0 && !card.hovered; interval: (card.entry?.seconds ?? 6) * 1000; onTriggered: Notifs.hideToast(card.entry) }
        }
    }
}
