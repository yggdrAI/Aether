import QtQuick
import Quickshell.Hyprland
import qs.components
import qs.services

Row {
    id: root
    spacing: 0
    readonly property var ids: {
        const seen = new Set([1, 2, 3]);
        for (const w of Hyprland.workspaces.values) if (w.id > 0) seen.add(w.id);
        return [...seen].sort((a, b) => a - b);
    }
    Repeater {
        model: root.ids
        Item {
            id: cell
            required property int modelData
            readonly property var ws: Hyprland.workspaces.values.find(w => w.id === modelData) ?? null
            readonly property bool current: Compositor.workspace === modelData
            readonly property int count: ws?.toplevels.values.length ?? 0
            readonly property string tip: `Workspace ${modelData}` + (count ? `  ·  ${count} window${count > 1 ? "s" : ""}` : "  ·  empty")
            width: pill.width + 8; height: 28
            Rectangle {
                id: pill
                anchors.centerIn: parent
                width: cell.current ? 24 : 7
                height: area.containsMouse ? 9 : 7
                radius: height / 2
                color: cell.ws?.urgent ? Theme.red : cell.current ? Theme.accent : cell.count ? Theme.textMuted : area.containsMouse ? Theme.textMuted : Theme.ink(0.22)
                Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.give } }
                Behavior on height { NumberAnimation { duration: Theme.fast } }
                Behavior on color { ColorAnimation { duration: Theme.normal } }
            }
            MouseArea {
                id: area
                anchors.fill: parent; hoverEnabled: true
                onClicked: Compositor.focusWorkspace(cell.modelData)
                onContainsMouseChanged: containsMouse ? Tips.show(cell, cell.tip) : Tips.hide(cell)
            }
        }
    }
}
