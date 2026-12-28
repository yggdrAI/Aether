import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

// Layout menu: under the maximise button, or in the middle of the screen from Super+Z
PanelWindow {
    id: root
    property var at: ({ x: 0, y: 0, keys: false })
    readonly property bool open: Snap.menu !== null
    property bool ready: false
    property bool drawing: false // choosing a free area on the grid
    property int tile: 0
    property int zone: 0
    function begin(): void {
        if (!Snap.menu) return;
        at = Snap.menu; drawing = false; tile = at.keys ? 1 : -1; zone = 0;
        if (at.keys) card.forceActiveFocus();
    }
    Component.onCompleted: { begin(); ready = true; }
    Connections { target: Snap; function onMenuChanged() { root.begin(); } }
    screen: (at.keys ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name)
        : Quickshell.screens.find(s => at.x >= s.x && at.x < s.x + s.width && at.y >= s.y && at.y < s.y + s.height)) ?? Quickshell.screens[0]
    anchors { top: true; left: true }
    readonly property real sw: screen?.width ?? 1920
    readonly property real sh: screen?.height ?? 1080
    readonly property bool above: !at.keys && at.y - (screen?.y ?? 0) + card.height + 20 > sh // no room below the button
    margins.left: at.keys ? (sw - width) / 2 : Math.max(0, Math.min(sw - width, at.x - (screen?.x ?? 0) - width / 2))
    margins.top: at.keys ? (sh - height) / 2 : above ? at.y - (screen?.y ?? 0) - 34 - card.height - 40 : at.y - (screen?.y ?? 0) - 36
    implicitWidth: 520; implicitHeight: 420
    visible: open || card.opacity > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: root.open ? card : null }
    WlrLayershell.namespace: "aether-snap"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open && at.keys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HyprlandFocusGrab { active: root.open && root.at.keys; windows: [root]; onCleared: Snap.close() }

    Glass {
        part: "snap"
        id: card
        focus: true
        x: 40; y: 40
        width: 440; height: body.height + 32
        radius: 20
        property bool shown: root.ready && root.open
        opacity: shown ? 1 : 0; scale: shown ? 1 : 0.95
        transformOrigin: root.at.keys ? Item.Center : root.above ? Item.Bottom : Item.Top
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        HoverHandler { onHoveredChanged: Snap.held = hovered }

        function go(dx: int, dy: int): void { // arrows walk through zones, then to the next layout
            const n = Snap.all.length, z = Snap.all[root.tile].zones;
            if (dy) { const to = root.tile + dy * 4; if (to >= 0 && to < n) { root.tile = to; root.zone = Math.min(root.zone, Snap.all[to].zones.length - 1); } return; }
            if (root.zone + dx >= 0 && root.zone + dx < z.length) { root.zone += dx; return; }
            root.tile = (root.tile + dx + n) % n; root.zone = dx > 0 ? 0 : Snap.all[root.tile].zones.length - 1;
        }
        Keys.onEscapePressed: root.drawing ? root.drawing = false : Snap.close()
        Keys.onLeftPressed: go(-1, 0)
        Keys.onRightPressed: go(1, 0)
        Keys.onUpPressed: go(0, -1)
        Keys.onDownPressed: go(0, 1)
        Keys.onTabPressed: go(1, 0)
        Keys.onReturnPressed: Snap.apply(Snap.all[root.tile].zones, root.zone)
        Keys.onPressed: e => { // 1-9: a layout, with the window in its first zone
            const n = e.key - Qt.Key_1;
            if (n >= 0 && n < Math.min(9, Snap.all.length)) { Snap.apply(Snap.all[n].zones, 0); e.accepted = true; }
        }

        Column {
            id: body
            x: 16; y: 16; width: parent.width - 32; spacing: 14
            Grid {
                visible: !root.drawing
                columns: 4; spacing: 8
                Repeater {
                    model: Snap.all
                    LayoutTile {
                        required property var modelData
                        required property int index
                        layout: modelData
                        current: root.tile === index ? root.zone : -1
                        onEntered: z => { root.tile = index; root.zone = z; }
                        onChosen: z => Snap.apply(modelData.zones, z)
                    }
                }
            }
            Item { // drag over the grid to give the window exactly that area
                id: grid
                visible: root.drawing
                width: parent.width; height: 206
                readonly property int cols: 6
                readonly property int rows: 4
                property point a: Qt.point(-1, -1)
                property point b: Qt.point(-1, -1)
                readonly property rect cells: a.x < 0 ? Qt.rect(-1, -1, 0, 0) : Qt.rect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(a.x - b.x) + 1, Math.abs(a.y - b.y) + 1)
                onVisibleChanged: a = Qt.point(-1, -1)
                Repeater {
                    model: grid.cols * grid.rows
                    Rectangle {
                        required property int index
                        readonly property int cx: index % grid.cols
                        readonly property int cy: Math.floor(index / grid.cols)
                        readonly property bool lit: cx >= grid.cells.x && cx < grid.cells.x + grid.cells.width && cy >= grid.cells.y && cy < grid.cells.y + grid.cells.height
                        x: cx * grid.width / grid.cols + 2; y: cy * grid.height / grid.rows + 2
                        width: grid.width / grid.cols - 4; height: grid.height / grid.rows - 4
                        radius: 7; color: lit ? Theme.accent : Theme.ink(0.10)
                        border { width: 1; color: lit ? "transparent" : Theme.ink(0.14) }
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                    }
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true
                    function cell(e: var): point { return Qt.point(Math.max(0, Math.min(grid.cols - 1, Math.floor(e.x / width * grid.cols))), Math.max(0, Math.min(grid.rows - 1, Math.floor(e.y / height * grid.rows)))); }
                    onPressed: e => { grid.a = cell(e); grid.b = grid.a; }
                    onPositionChanged: e => { grid.b = cell(e); if (!pressed) grid.a = grid.b; }
                    onReleased: { const c = grid.cells; Snap.apply(Snap.around(c.x / grid.cols, c.y / grid.rows, c.width / grid.cols, c.height / grid.rows), 0); }
                }
            }
            Rectangle { width: parent.width; height: 1; color: Theme.border }
            Row {
                spacing: 4
                component Action: Rectangle {
                    id: act
                    property string icon
                    property string label
                    property bool on: false
                    signal clicked()
                    width: (body.width - 20) / 6; height: 46; radius: 12
                    color: on ? Theme.surfaceActive : m.containsMouse ? Theme.surfaceHover : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 6; name: act.icon; size: 18 }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 27; text: act.label; font.pixelSize: 10; color: Theme.textMuted }
                    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: act.clicked() }
                }
                Action { icon: "auto_awesome_mosaic"; label: "Arrange all"; onClicked: Snap.arrange() }
                Action { icon: "grid_on"; label: "Free area"; on: root.drawing; onClicked: root.drawing = !root.drawing }
                Action { icon: "bookmark_add"; label: "Save this"; onClicked: Snap.saveCurrent() }
                Action { icon: "undo"; label: "Undo"; onClicked: Snap.undo() }
                Action { icon: "view_quilt"; label: "Tile all"; onClicked: Snap.tile() }
                Action { icon: "select_window"; label: "Free all"; onClicked: Snap.auto() }
            }
        }
    }
}
