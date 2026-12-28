import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.components
import qs.services

// Right-click on a preview. Lies in the same window as the previews, so it has a solid ground of its own.
Item {
    id: root
    property var toplevel: null
    readonly property bool open: toplevel !== null
    property var shown: null // stays while it fades
    signal acted(what: string)
    function popup(t: var, x: real, y: real): void { shown = toplevel = t; card.x = Math.max(6, Math.min(width - card.width - 6, x)); card.y = Math.max(6, Math.min(height - card.height - 6, y)); }
    function close(): void { toplevel = null; }
    function act(what: string, id: int): void {
        const t = toplevel; close(); if (!t) return;
        if (what === "minimise") Tasks.minimise(t); else if (what === "close") Tasks.shut(t); else if (what === "send") Tasks.send(t, id);
        acted(what); // going to a window is up to whoever shows the menu
        if (what === "focus") Tasks.focus(t); else if (what === "maximise") Tasks.maximise(t);
    }
    readonly property alias card: card
    readonly property var workspaces: { const s = new Set([1, 2, 3]); for (const w of Hyprland.workspaces.values) if (w.id > 0) s.add(w.id); let n = 1; while (s.has(n)) n++; s.add(n); return [...s].sort((a, b) => a - b).slice(0, 10); }
    anchors.fill: parent; z: 100
    MouseArea { anchors.fill: parent; enabled: root.open; acceptedButtons: Qt.AllButtons; onClicked: root.close() }
    component Entry: Rectangle {
        id: e
        property string icon
        property string label
        property bool danger: false
        signal chosen()
        width: 204; height: 31; radius: 10; color: !m.containsMouse ? "transparent" : danger ? Qt.alpha(Theme.red, 0.75) : Theme.surfaceHover
        Icon { x: 9; height: 31; name: e.icon; size: 16; color: Theme.textMuted }
        Label { x: 34; height: 31; text: e.label; font.pixelSize: 12 }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: e.chosen() }
    }
    Item {
        id: card
        width: 216; height: list.height + 12
        opacity: root.open ? 1 : 0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Rectangle { anchors.fill: parent; radius: glass.corner; color: Qt.alpha(Theme.inverse, 0.86) }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Glass {
            id: glass
            part: "menus"
            anchors.fill: parent; radius: 18; depth: 0.4
            Column {
                id: list
                x: 6; y: 6
                Entry { icon: "open_in_full"; label: Tasks.minimised(root.shown) ? "Restore" : "Go to this window"; onChosen: root.act("focus", 0) }
                Entry { icon: "remove"; label: "Minimise"; visible: !Tasks.minimised(root.shown); onChosen: root.act("minimise", 0) }
                Entry { icon: "crop_square"; label: "Maximise or restore size"; onChosen: root.act("maximise", 0) }
                Item {
                    width: 204; height: 54
                    Label { x: 10; height: 22; text: "Move to workspace"; font.pixelSize: 11; color: Theme.textFaint }
                    Row {
                        x: 8; y: 23; spacing: 3
                        Repeater {
                            model: root.workspaces
                            Rectangle {
                                required property int modelData
                                readonly property bool here: Tasks.home(root.shown) === modelData
                                width: Math.min(26, (188 - (root.workspaces.length - 1) * 3) / root.workspaces.length); height: 26; radius: 8
                                color: here ? Theme.accent : n.containsMouse ? Theme.surfaceActive : Theme.surface
                                Label { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 11; color: parent.here ? Theme.accentInk : Theme.text }
                                MouseArea { id: n; anchors.fill: parent; hoverEnabled: true; enabled: !parent.here; onClicked: root.act("send", parent.modelData) }
                            }
                        }
                    }
                }
                Entry { icon: "close"; label: "Close"; danger: true; onChosen: root.act("close", 0) }
            }
        }
    }
}
