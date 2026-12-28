import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components

Row {
    id: root
    property real maxWidth: 400
    readonly property var win: ToplevelManager.activeToplevel
    readonly property string app: win ? (DesktopEntries.heuristicLookup(win.appId)?.name ?? win.appId) : "Desktop"
    readonly property string title: win && win.title !== app ? win.title : ""
    spacing: Theme.s2
    Label { id: name; text: root.app; font.weight: Font.DemiBold; height: 28 }
    Label {
        text: root.title; color: Theme.textMuted; height: 28; visible: text !== ""
        width: Math.min(implicitWidth, Math.max(0, root.maxWidth - name.width - root.spacing))
    }
}
