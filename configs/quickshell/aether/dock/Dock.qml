import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services

// Icons on a shelf of glass, or on nothing if set to clear. Hidden until the pointer touches
// the bottom edge, then magnified around the pointer.
PanelWindow {
    id: root
    required property var modelData
    property bool immersive: false // the copy that floats over an immersive window
    property bool revealed: false
    property var menuApp: null
    property real menuX: 0
    // Window previews: open after a short rest on a running app, then follow the pointer
    property string peekId: ""
    readonly property int peekIndex: Apps.dock.findIndex(a => a.id === peekId)
    readonly property var peekWindows: peekIndex < 0 ? [] : Apps.dock[peekIndex].windows.map(w => Compositor.handle(w)).filter(h => h)
    // Changes wait a moment, so crossing other icons on the way to a preview does not close it
    onHoveredIndexChanged: if (hoveredIndex >= 0 && !peek.menuOpen) rest.restart(); else rest.stop()
    property var folderApp: null
    Timer {
        id: rest
        interval: root.peekId ? 170 : 300
        onTriggered: { const app = root.hoveredIndex >= 0 ? Apps.dock[root.hoveredIndex] : null; root.peekId = app?.windows.length && !root.menuApp && !root.folderApp && !zone.dragId ? app.id : ""; }
    }
    onOpenChanged: { if (!open) { peekId = ""; peek.closeMenu(); } }
    onPeekIdChanged: { if (peekId) Tasks.refresh(); else peek.closeMenu(); }
    readonly property bool open: !Ui.launcherOpen && (revealed || Ui.dockPeek || menuApp !== null || folderApp !== null || zone.dragId !== "") // never together with the launcher

    // Look
    readonly property real iconSize: 36
    readonly property real gap: 14
    readonly property real strength: Theme.style("dock") === "magnify" ? 0.547 * Math.min(1.15, 0.55 + 0.45 * Theme.travel) : 0  // hovered icon reaches 62px
    readonly property real reach: 100       // how far the magnification spreads
    readonly property real floor: 6         // space below the dots

    // Layout: "base" positions are the resting ones. warp() is the integral of the
    // magnification curve, fixed at the pointer, so slots stretch and never overlap.
    readonly property real pitch: iconSize + gap
    // Where each slot begins; a separator takes less room than an icon
    readonly property var starts: { const out = [0]; for (const a of Apps.dock) out.push(out[out.length - 1] + (a.separator ? 22 : pitch)); return out; }
    readonly property int total: Apps.dock.length
    property real span: starts[total] ?? 0
    readonly property real origin: width / 2 - span / 2
    function middle(i: int): real { return origin + ((starts[i] ?? 0) + (starts[i + 1] ?? pitch)) / 2; }
    readonly property bool hot: open && zone.containsMouse && menuApp === null && folderApp === null
    property real amount: hot ? 1 : 0
    property real cx: 0
    readonly property int hoveredIndex: {
        if (!hot) return -1;
        const at = zone.mapToItem(root.contentItem, zone.mouseX, 0).x - origin;
        if (at < 0 || at >= starts[total]) return -1;
        let i = 0; while (starts[i + 1] <= at) i++;
        return i;
    }
    // Where a window goes when it is minimised: the middle of its app's icon
    function spot(top: var): real { const i = Apps.dock.findIndex(a => a.windows.includes(top?.wayland)); return i < 0 ? width / 2 + sideways : middle(i) + sideways; }
    readonly property real sideways: (screen.width - width) / 2
    function warp(base: real): real {
        const u = base - cx, a = Math.max(-reach, Math.min(reach, u));
        return base + amount * strength / 2 * (a + reach / Math.PI * Math.sin(Math.PI * a / reach));
    }
    Behavior on span { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
    Behavior on amount { NumberAnimation { duration: Theme.time("dock", root.hot ? 170 : 220); easing.type: Easing.OutCubic } } // grows quickly, settles softly

    screen: modelData
    anchors.bottom: true
    // Resized in steps, so opening an app does not resize the surface
    implicitWidth: Math.min(screen.width, Math.ceil((starts[total] + 260) / 200) * 200)
    implicitHeight: 350 // room for the menu; everything outside the mask is click-through
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore // floats: never reserves space
    WlrLayershell.namespace: "aether-dock"
    WlrLayershell.layer: immersive ? WlrLayer.Overlay : WlrLayer.Top // stays beneath fullscreen windows
    mask: Region {
        item: root.open ? zone : Ui.launcherOpen ? null : strip
        Region { item: menu.visible ? menu : null }
        Region { item: box.visible ? box : null }
    }

    Item { id: strip; anchors.bottom: parent.bottom; x: zone.x; width: zone.width; height: 2 }

    HoverHandler {
        id: hover
        onHoveredChanged: hovered ? (leave.stop(), root.revealed = true) : leave.restart()
    }
    Timer { id: leave; interval: 120; onTriggered: { if (zone.dragId || hover.hovered || peek.hovered) return; root.revealed = false; root.menuApp = null; root.folderApp = null; root.peekId = ""; } }

    // The shelf under the icons. It grows with them, and is left out if the dock is set to clear.
    Glass {
        id: shelf
        part: "dock"; own: Theme.clear("dock") // with glass it matches the open panels
        x: root.warp(root.origin) - 12; width: root.warp(root.origin + root.span) - x + 12
        y: stage.y + stage.height - height + 1; height: 62
        radius: 20; depth: 0.35
        opacity: stage.opacity; visible: stage.visible
    }
    Item {
        id: stage
        width: parent.width; height: 104
        y: root.height - root.floor - height + (1 - shown) * 74 * Math.min(1, Theme.travel)
        transformOrigin: Item.Bottom; scale: 1 - Theme.away("dock", 0.06) * (1 - shown)
        property real shown: root.open ? 1 : 0
        Behavior on shown { NumberAnimation { duration: Theme.time("dock", root.open ? 230 : 170); easing.type: root.open ? Easing.OutQuint : Easing.InOutQuad } }
        opacity: Math.min(1, shown * 1.25)
        visible: shown > 0.001
        // Soft shadow that lifts the icons over bright windows
        layer.enabled: visible
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.33; shadowBlur: 0.5; blurMax: 20; shadowVerticalOffset: 1 }

        Repeater {
            id: slots
            model: ScriptModel { values: Apps.dock; objectProp: "id" }
            DockItem {
                required property var modelData
                required property int index
                property real place: root.starts[index] ?? 0
                Behavior on place { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                readonly property real edge: root.warp(root.origin + place)
                x: edge; width: root.warp(root.origin + place + (modelData.separator ? 22 : root.pitch)) - edge; height: stage.height
                size: width - root.gap
                separator: modelData.separator ?? false
                minis: modelData.folder && !modelData.icon ? modelData.apps : null
                held: zone.dragId === modelData.id; ink: shelf.ink
                icon: modelData.icon; recording: Recorder.state === "on" && modelData.id === "aether-capture"
                windows: modelData.windows.length
                focused: modelData.windows.some(w => w.activated)
                hovered: root.hoveredIndex === index; pressed: hovered && zone.pressed
            }
        }
    }

    // One input area for the whole dock: no gaps between icons, so no flicker
    MouseArea {
        id: zone
        anchors.bottom: parent.bottom
        x: root.origin - 44; width: root.span + 88; height: 92
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        // Hold a pinned icon and move it to rearrange the dock
        property string dragId: ""
        property string armed: ""
        property real from: 0
        property bool dragged: false
        onPressed: e => { dragged = false; from = e.x; const a = root.hoveredIndex >= 0 ? Apps.dock[root.hoveredIndex] : null; armed = e.button === Qt.LeftButton && a?.pinned && !root.menuApp ? a.id : ""; }
        onReleased: { if (dragId) { Apps.settle(); dragId = ""; if (!hover.hovered) leave.restart(); } armed = ""; }
        onCanceled: { Apps.moving = null; dragId = armed = ""; }
        onPositionChanged: e => {
            root.cx = x + e.x;
            if (armed && !dragId && Math.abs(e.x - from) > 14) { dragId = armed; dragged = true; root.peekId = ""; root.folderApp = null; }
            const i = root.hoveredIndex, over = dragId && i >= 0 ? Apps.dock[i] : null;
            if (!over?.pinned || over.id === dragId) return;
            // Swap once the pointer is past the middle, so two icons never trade places back and forth
            const mine = Apps.dock.findIndex(a => a.id === dragId), mid = root.middle(i);
            if (mine < i ? x + e.x > mid : x + e.x < mid) Apps.move(dragId, over.id);
        }
        onEntered: root.cx = x + mouseX
        onClicked: e => press(root.hoveredIndex, e.button)
        function press(i: int, button: int): void {
            if (dragged) { dragged = false; return; }
            if (root.menuApp || root.folderApp) { root.menuApp = root.folderApp = null; return; }
            if (i < 0) return;
            const app = Apps.dock[i], item = slots.itemAt(i);
            root.peekId = ""; rest.stop();
            if (button === Qt.RightButton) { root.menuX = item.x + item.width / 2; root.menuApp = app; return; }
            if (app.separator) return;
            if (app.folder) { root.menuX = item.x + item.width / 2; root.folderApp = app; return; }
            Ui.close();
            if (button === Qt.MiddleButton || !app.windows.length) { item.launch(); Apps.start(app); }
            else Apps.activate(app);
        }
    }

    Glass {
        id: tip
        part: "previews"
        readonly property int index: root.hoveredIndex
        readonly property bool shown: index >= 0 && !peek.shown && !Apps.dock[index]?.separator
        property int last: 0
        onIndexChanged: if (index >= 0) last = index
        readonly property real mid: root.warp(root.middle(last))
        x: mid - width / 2
        y: root.height - 122 - (shown ? 4 : 0)
        width: tipText.implicitWidth + 22; height: 28
        radius: 14; depth: 0.3
        opacity: shown ? root.amount : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Label { id: tipText; anchors.centerIn: parent; text: Apps.dock[tip.last]?.name ?? ""; font.pixelSize: 12 }
    }

    Glass {
        id: menu
        part: "menus"
        readonly property bool shown: root.menuApp !== null
        property var app: null
        Connections { target: root; function onMenuAppChanged() { if (root.menuApp) menu.app = root.menuApp; } }
        visible: opacity > 0.01
        opacity: shown ? 1 : 0
        width: 232; height: items.height + 12
        x: Math.max(4, Math.min(root.width - width - 4, root.menuX - width / 2))
        y: root.height - 84 - height - (shown ? 4 : 4 - Theme.away("menus", 8))
        transform: Scale { origin.x: root.menuX - menu.x; origin.y: menu.height + 20; xScale: 1 - Theme.away("menus", 0.07) * (1 - menu.opacity); yScale: xScale }
        radius: 18; depth: 0.4
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }

        component MenuRow: Rectangle {
            id: entry
            property string icon
            property string label
            signal chosen()
            width: 220; height: 32; radius: 12
            color: rowMouse.containsMouse ? Theme.surfaceHover : "transparent"
            Icon { x: 9; height: 32; name: entry.icon; size: 16; color: Theme.textMuted }
            Label { x: 34; width: 178; height: 32; text: entry.label; font.pixelSize: 12; textFormat: Text.PlainText }
            MouseArea { id: rowMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { entry.chosen(); root.menuApp = null; } }
        }
        Column {
            id: items
            x: 6; y: 6
            Repeater { // jump straight to one of several windows
                model: (menu.app?.windows.length ?? 0) > 1 ? menu.app.windows.slice(0, 4) : []
                MenuRow { required property var modelData; icon: "web_asset"; label: modelData?.title ?? ""; onChosen: Compositor.focusWindow(modelData) }
            }
            MenuRow { icon: "open_in_new"; label: menu.app?.windows.length ? "New window" : "Open"; visible: !!menu.app?.entry; onChosen: Apps.start(menu.app) }
            MenuRow {
                visible: !!menu.app?.entry || !!menu.app?.folder || !!menu.app?.separator
                icon: menu.app?.pinned ? "keep_off" : "keep"; label: menu.app?.separator ? "Remove separator" : menu.app?.folder ? "Dissolve folder" : menu.app?.pinned ? "Unpin from dock" : "Pin to dock"
                onChosen: Apps.togglePin(menu.app.id)
            }
            MenuRow { icon: "palette"; label: "Name, icon and more"; visible: !!menu.app?.entry; onChosen: Apps.manage("personalise", menu.app.id) }
            MenuRow { icon: "info"; label: "App details"; visible: !!menu.app?.entry; onChosen: Apps.manage("app", menu.app.id) }
            MenuRow { icon: "tune"; label: "Arrange dock"; visible: !!menu.app?.folder || !!menu.app?.separator; onChosen: Apps.manage("dock", "") }
            MenuRow { icon: "delete"; label: "Uninstall"; visible: !!menu.app?.entry; onChosen: Apps.manage("uninstall", menu.app.id) }
            MenuRow {
                visible: (menu.app?.windows.length ?? 0) > 0
                icon: "close"; label: (menu.app?.windows.length ?? 0) > 1 ? "Close all windows" : "Close window"
                onChosen: menu.app.windows.forEach(w => w.close())
            }
        }
    }

    // ---- an opened folder
    Glass {
        id: box
        part: "menus"
        readonly property bool shown: root.folderApp !== null
        property var app: null
        Connections { target: root; function onFolderAppChanged() { if (root.folderApp) box.app = root.folderApp; } }
        readonly property int across: Math.min(4, Math.max(2, box.app?.apps.length ?? 0))
        visible: opacity > 0.01; opacity: shown ? 1 : 0
        width: across * 78 + 16; height: Math.min(246, title.height + Math.ceil((app?.apps.length ?? 0) / across) * 78 + 14)
        x: Math.max(4, Math.min(root.width - width - 4, root.menuX - width / 2)); y: root.height - 88 - height - (shown ? 4 : 4 - Theme.away("menus", 8))
        transform: Scale { origin.x: root.menuX - box.x; origin.y: box.height + 20; xScale: 1 - Theme.away("menus", 0.1) * (1 - box.opacity); yScale: xScale }
        radius: 20; depth: 0.4
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Label { id: title; x: 16; height: 34; text: box.app?.name ?? ""; textFormat: Text.PlainText; font { pixelSize: 12; weight: Font.DemiBold } }
        GridView {
            x: 8; y: 34; width: parent.width - 8; height: parent.height - 40; cellWidth: 78; cellHeight: 78; clip: true; boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: box.visible ? box.app?.apps ?? [] : []; objectProp: "id" }
            delegate: Rectangle {
                id: inBox
                required property var modelData
                readonly property var open: box.app.windows.filter(w => DesktopEntries.heuristicLookup(w.appId)?.id === modelData.id)
                width: 74; height: 74; radius: 14; color: boxMouse.containsMouse ? Theme.surfaceHover : "transparent"
                AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 9; implicitSize: 36; icon: inBox.modelData.icon }
                Label { x: 3; y: 48; width: 68; horizontalAlignment: Text.AlignHCenter; text: inBox.modelData.name; textFormat: Text.PlainText; font.pixelSize: 11; color: Theme.textMuted }
                Rectangle { visible: inBox.open.length > 0; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 } width: 4; height: 4; radius: 2; color: Theme.accent }
                MouseArea { id: boxMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { root.folderApp = null; Ui.close(); Apps.activate({ id: inBox.modelData.id, entry: inBox.modelData, windows: inBox.open }); } }
            }
        }
    }

    // ---- every window of the app under the pointer; the dock stays while the pointer is there
    Peek { id: peek; dock: root; onHoveredChanged: if (hovered) leave.stop(); else if (!hover.hovered) leave.restart() }
}
