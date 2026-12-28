//@ pragma AppId obsidian-omen-overlay
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
// Drawn over everything by the compositor, also over full screen games. Clicks go through it.
ShellRoot {
    Component.onCompleted: D.calm = true
    PanelWindow {
        id: w
        readonly property var o: D.live?.overlay ?? ({})
        readonly property string at: o.place ?? "top-left"
        color: "transparent"; exclusionMode: ExclusionMode.Ignore; visible: D.live !== null
        WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "obsidian-omen-overlay"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        anchors { top: at.startsWith("top"); bottom: at.startsWith("bottom"); left: at.endsWith("left"); right: at.endsWith("right") }
        margins { top: o.margin ?? 14; bottom: o.margin ?? 14; left: o.margin ?? 14; right: o.margin ?? 14 }
        implicitWidth: osd.width; implicitHeight: osd.height; mask: Region {}
        Osd { id: osd; o: w.o }
    }
}
