import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

// Alt+Tab: every window, most recently used first. Letting go of Alt switches (services/Tasks.qml).
PanelWindow {
    id: root
    readonly property bool open: Tasks.switching && Tasks.drawn
    property real progress: 0
    Component.onCompleted: progress = Qt.binding(() => open ? 1 : 0)
    Behavior on progress { NumberAnimation { duration: root.open ? Theme.normal : Theme.fast; easing.type: Easing.OutCubic } }
    property var items: []      // stays while it fades
    readonly property var now: Tasks.choices
    onNowChanged: if (Tasks.switching) items = now
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    readonly property var pack: Tasks.pack(items.map(t => Tasks.aspect(t)), screen.width * 0.82 - 56, screen.height * 0.78 - 56, 22, 32, items.length > 6 ? 150 : 180)
    implicitWidth: Math.max(300, pack.wide + 56) + 80; implicitHeight: Math.max(120, pack.tall + 56) + 80
    visible: open || progress > 0.01
    onVisibleChanged: if (visible) { items = now; keys.forceActiveFocus(); }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HyprlandFocusGrab { active: root.open; windows: [root]; onCleared: if (Tasks.switching) Tasks.cancel() }
    Glass {
        id: panel
        part: "switcher"
        anchors { fill: parent; margins: 40 }
        radius: 26
        opacity: root.progress; scale: 0.97 + 0.03 * root.progress
        Item {
            id: keys
            focus: true
            Keys.onPressed: e => {
                const n = root.items.length, at = root.pack.at, i = Tasks.index;
                e.accepted = true;
                if (e.key === Qt.Key_Escape) Tasks.cancel();
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) Tasks.choose();
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) Tasks.step(1);
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) Tasks.step(-1);
                else if (e.key === Qt.Key_Delete) Tasks.shut(Tasks.choices[i]);
                else if ((e.key === Qt.Key_Down || e.key === Qt.Key_Up) && at[i]) { // the nearest one in the next row
                    const down = e.key === Qt.Key_Down, mid = k => at[k].x + at[k].w / 2, rows = [...new Set(at.map(a => a.y))].filter(y => down ? y > at[i].y : y < at[i].y);
                    if (rows.length) { const y = down ? Math.min(...rows) : Math.max(...rows); let b = -1; for (let k = 0; k < n; k++) if (at[k].y === y && (b < 0 || Math.abs(mid(k) - mid(i)) < Math.abs(mid(b) - mid(i)))) b = k; Tasks.index = b; }
                } else e.accepted = false;
            }
        }
        Item {
            id: field // the previews are laid out for the whole screen; the panel is only as large as they are
            x: (parent.width - root.pack.wide) / 2 - root.pack.x; y: 28 - root.pack.y
            readonly property var cell: root.pack.at[Tasks.index] ?? null
            Rectangle { // slides to the chosen one
                visible: field.cell !== null
                x: (field.cell?.x ?? 0) - 12; y: (field.cell?.y ?? 0) - 12; width: (field.cell?.w ?? 0) + 24; height: (field.cell?.h ?? 0) + 44
                radius: 18; color: Theme.surfaceActive
                Behavior on x { enabled: root.progress > 0.5; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: root.progress > 0.5; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                Behavior on width { enabled: root.progress > 0.5; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
            }
            Repeater {
                model: ScriptModel { values: root.items; objectProp: "address" }
                Tile {
                    required property var modelData
                    required property int index
                    readonly property var at: root.pack.at[index] ?? { x: 0, y: 0, w: 100, h: 60 }
                    toplevel: modelData; running: root.open; selected: Tasks.index === index
                    there: Tasks.home(modelData) !== Compositor.workspace
                    x: at.x; y: at.y; width: at.w; height: at.h
                    onPointed: Tasks.index = index
                    onChosen: { Tasks.index = index; Tasks.choose(); }
                }
            }
        }
    }
}
