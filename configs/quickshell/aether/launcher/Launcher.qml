import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

PanelWindow {
    id: root
    property bool ready: false
    Component.onCompleted: ready = true
    readonly property bool open: ready && Ui.launcherOpen
    property list<var> companions: [] // windows that stay clickable: bar and dock
    property alias query: input.text
    // A leading ":" switches to emoji
    readonly property bool emoji: query.startsWith(":")
    property var emojiList: []
    FileView { path: root.emoji || root.emojiList.length ? Quickshell.shellPath("services/emoji.json") : ""; onLoaded: root.emojiList = JSON.parse(text()).map(e => ({ id: e[0], glyph: e[0], name: e[1], icon: "" })) }
    property string tab: ""        // "", fav, recent or one of your categories
    property var folder: null      // an opened folder tile
    property var menuFor: null     // right-clicked app
    readonly property var results: {
        if (!emoji) return query.trim() ? Apps.search(query) : folder ? folder.apps : Apps.tab(tab);
        const words = query.slice(1).trim().toLowerCase().split(/\s+/);
        return emojiList.filter(e => words.every(w => (" " + e.name).includes(" " + w))).slice(0, 240);
    }

    component MenuRow: Rectangle {
        id: entry
        property string icon
        property string label
        signal chosen()
        width: 202; height: 31; radius: 11; color: rowMouse.containsMouse ? Theme.surfaceHover : "transparent"
        Icon { x: 9; height: 31; name: entry.icon; size: 16; color: Theme.textMuted }
        Label { x: 34; width: 160; height: 31; text: entry.label; font.pixelSize: 12 }
        MouseArea { id: rowMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { root.menuFor = null; entry.chosen(); input.forceActiveFocus(); } }
    }

    visible: open || panel.opacity > 0.01
    anchors.bottom: true
    margins.bottom: 68 // with the shadow's room below the panel this clears the dock
    implicitWidth: 720; implicitHeight: 640
    mask: Region { item: panel }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aether-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onOpenChanged: if (open) { input.text = Ui.query; Ui.query = ""; tab = ""; folder = null; menuFor = null; grid.currentIndex = 0; grid.positionViewAtBeginning(); input.forceActiveFocus(); }
    onTabChanged: grid.positionViewAtBeginning()
    onFolderChanged: grid.positionViewAtBeginning()
    onResultsChanged: grid.currentIndex = results.length ? 0 : -1
    function step(by: int): void { const i = Apps.tabs.findIndex(t => t[0] === tab); folder = null; tab = Apps.tabs[(i + by + Apps.tabs.length) % Apps.tabs.length][0]; tabs.positionViewAtIndex(Apps.tabs.findIndex(t => t[0] === tab), ListView.Contain); }
    function run(entry: var): void { if (!entry) return; if (entry.folder) { folder = entry; return; } if (entry.glyph) Quickshell.execDetached(["wl-copy", "--", entry.glyph]); else Apps.launch(entry); Ui.close(); }

    HyprlandFocusGrab { active: root.open; windows: [root, ...root.companions]; onCleared: Ui.close() }

    Glass {
        part: "launcher"
        id: panel
        width: 640; height: 580
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.open ? 24 : 60
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.97
        transformOrigin: Item.Bottom
        radius: 26
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut } }
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        MouseArea { anchors.fill: parent }

        Rectangle {
            id: field
            x: 20; y: 20; width: parent.width - 40; height: 46
            radius: Theme.radius; color: Theme.surface
            border { width: 1; color: input.text ? Theme.accent : Theme.border }
            Icon { x: 14; height: parent.height; name: "search"; size: 20; color: Theme.accent }
            Label { x: 44; height: parent.height; text: "Search applications, or type : for emoji"; color: Theme.textFaint; font.pixelSize: 15; visible: !input.text }
            TextInput {
                id: input
                x: 44; width: parent.width - 58; height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; selectionColor: Theme.accent; clip: true
                font { family: Theme.font; pixelSize: 15; weight: Font.Medium }
                Keys.onPressed: e => {
                    if ((e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) && e.modifiers & Qt.ControlModifier) { root.step(e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier) ? 1 : -1); e.accepted = true; return; }
                    const move = { [Qt.Key_Up]: () => grid.moveCurrentIndexUp(), [Qt.Key_Down]: () => grid.moveCurrentIndexDown() };
                    if (move[e.key]) move[e.key]();
                    else if (e.key === Qt.Key_Right && cursorPosition === text.length || e.key === Qt.Key_Tab) grid.moveCurrentIndexRight();
                    else if (e.key === Qt.Key_Left && (!text || grid.currentIndex > 0) || e.key === Qt.Key_Backtab) grid.moveCurrentIndexLeft();
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.run(root.results[grid.currentIndex]);
                    else if (e.key === Qt.Key_Escape) { if (root.menuFor) root.menuFor = null; else if (text) text = ""; else if (root.folder) root.folder = null; else Ui.close(); }
                    else return;
                    e.accepted = true;
                }
            }
        }

        ListView { // your categories; Ctrl+Tab steps through them
            id: tabs
            x: 20; y: 76; width: 600; height: 28; orientation: ListView.Horizontal; spacing: 4; clip: true; boundsBehavior: Flickable.StopAtBounds
            visible: !input.text && !root.folder && Apps.tabs.length > 1
            model: ScriptModel { values: Apps.tabs }
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: root.tab === modelData[0]
                width: chipRow.implicitWidth + 20; height: 26; radius: 9
                color: on ? Theme.accent : chipMouse.containsMouse ? Theme.surfaceHover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Row { id: chipRow; x: 10; spacing: 5; Icon { visible: !!chip.modelData[2]; height: 26; name: chip.modelData[2] ?? ""; size: 15; color: chip.on ? Theme.accentInk : Theme.textMuted } Label { height: 26; text: chip.modelData[1]; textFormat: Text.PlainText; font.pixelSize: 12; color: chip.on ? Theme.accentInk : Theme.textMuted } }
                MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { root.tab = chip.modelData[0]; input.forceActiveFocus(); } }
            }
            WheelHandler { onWheel: e => { const v = parent; v.contentX = Math.max(0, Math.min(Math.max(0, v.contentWidth - v.width), v.contentX - (e.angleDelta.y || e.angleDelta.x))); } }
        }
        Rectangle { // back out of a folder
            visible: !!root.folder && !input.text; x: 20; y: 76; width: backRow.implicitWidth + 20; height: 26; radius: 9; color: backMouse.containsMouse ? Theme.surfaceHover : Theme.surface
            Row { id: backRow; x: 8; spacing: 5; Icon { height: 26; name: "arrow_back"; size: 15; color: Theme.textMuted } Label { height: 26; text: root.folder?.name ?? ""; textFormat: Text.PlainText; font.pixelSize: 12 } }
            MouseArea { id: backMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.folder = null }
        }
        Label {
            id: heading
            visible: !tabs.visible && (!root.folder || !!input.text)
            x: 28; y: 80; height: 20
            text: root.emoji ? "Emoji  ·  Enter copies" : input.text ? `${root.results.length} result${root.results.length === 1 ? "" : "s"}` : "All applications"
            color: Theme.textMuted; font.pixelSize: 12
        }

        GridView {
            id: grid
            x: 20; y: 108; width: 600; height: 396
            cellWidth: 100; cellHeight: 99
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationWraps: false
            highlightMoveDuration: Theme.fast
            model: ScriptModel { values: root.results; objectProp: "id" }
            highlight: Rectangle { radius: Theme.radius; color: Theme.surfaceHover; border { width: 1; color: Theme.border } }
            delegate: Item {
                id: tile
                required property var modelData
                required property int index
                width: 100; height: 99
                Label { visible: !!tile.modelData.glyph; anchors.horizontalCenter: parent.horizontalCenter; y: 12; text: tile.modelData.glyph ?? ""; font { family: "Noto Color Emoji"; pixelSize: 34 } }
                Rectangle { // folder: its first apps
                    visible: !!tile.modelData.folder && !tile.modelData.icon; anchors.horizontalCenter: parent.horizontalCenter; y: 13; width: 46; height: 46; radius: 13; color: Theme.surfaceHover; border { width: 1; color: Theme.border }
                    Grid { anchors.centerIn: parent; columns: 2; spacing: 3; Repeater { model: (tile.modelData.folder ? tile.modelData.apps : []).slice(0, 4); AppIcon { required property var modelData; implicitSize: 16; icon: modelData.icon } } }
                }
                AppIcon {
                    visible: !tile.modelData.glyph && !(tile.modelData.folder && !tile.modelData.icon)
                    anchors.horizontalCenter: parent.horizontalCenter; y: 13
                    implicitSize: 44; icon: tile.modelData.icon ?? ""
                    lit: tile.GridView.isCurrentItem
                    scale: tileMouse.pressed ? 0.94 : lit ? 1.08 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.give } }
                }
                Label {
                    x: 6; y: 64; width: 88; height: 28
                    text: tile.modelData.name; font.pixelSize: 11
                    color: tile.GridView.isCurrentItem ? Theme.text : Theme.textMuted
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignTop
                    wrapMode: Text.Wrap; maximumLineCount: 2
                }
                MouseArea {
                    id: tileMouse
                    anchors.fill: parent; hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPositionChanged: grid.currentIndex = tile.index
                    onClicked: e => {
                        if (root.menuFor) { root.menuFor = null; return; }
                        if (e.button === Qt.LeftButton) return root.run(tile.modelData);
                        if (tile.modelData.glyph) return;
                        if (tile.modelData.folder) return Apps.manage("launcher", "");
                        const p = mapToItem(panel, e.x, e.y); menu.x = Math.min(p.x, panel.width - menu.width - 10); menu.y = Math.min(p.y, panel.height - menu.height - 10); root.menuFor = tile.modelData;
                    }
                }
            }
        }
        Label { anchors.centerIn: grid; visible: !root.results.length; text: input.text ? "Nothing matches that search" : "No apps here yet. Right-click an app in All to add it."; color: Theme.textFaint }

        Rectangle { x: 20; y: 516; width: 600; height: 1; color: Theme.border }
        Label { x: 28; y: 517; height: 62; text: Quickshell.env("USER") ?? ""; font.weight: Font.DemiBold }
        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 517; height: 62; text: "Right-click an app to pin, hide or change it"; color: Theme.textFaint; font.pixelSize: 11 }
        Row {
            anchors { right: parent.right; rightMargin: 20 } y: 534
            BarButton { onClicked: Apps.manage("", "") ; Icon { name: "widgets"; height: 28 } }
            BarButton { onClicked: { Ui.close(); Panels.lock(); } Icon { name: "lock"; height: 28 } }
            BarButton { onClicked: { Ui.close(); Panels.power(); } Icon { name: "power_settings_new"; height: 28 } }
        }

        MouseArea { anchors.fill: parent; visible: !!root.menuFor; acceptedButtons: Qt.AllButtons; onClicked: root.menuFor = null }
        Rectangle {
            id: menu
            property var app: null
            Connections { target: root; function onMenuForChanged() { if (root.menuFor) menu.app = root.menuFor; } }
            readonly property string appId: app?.id ?? ""
            width: 214; height: menuItems.height + 12; radius: 16
            color: Qt.rgba(Theme.glass.r, Theme.glass.g, Theme.glass.b, 1); border { width: 1; color: Theme.borderBright }
            opacity: root.menuFor ? 1 : 0; visible: opacity > 0.01; scale: root.menuFor ? 1 : 0.96; transformOrigin: Item.TopLeft
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
            Column {
                id: menuItems
                x: 6; y: 6
                MenuRow { icon: "open_in_new"; label: "Open"; onChosen: root.run(menu.app) }
                MenuRow { readonly property bool on: Apps.pinned.includes(menu.appId); icon: on ? "keep_off" : "keep"; label: on ? "Unpin from dock" : "Pin to dock"; onChosen: Apps.togglePin(menu.appId) }
                MenuRow { readonly property bool on: Apps.menu.favourites.includes(menu.appId); icon: "star"; label: on ? "Remove from favourites" : "Add to favourites"; onChosen: Apps.flip("favourites", menu.appId) }
                MenuRow { readonly property bool on: Apps.menu.hidden.includes(menu.appId); icon: on ? "visibility" : "visibility_off"; label: on ? "Show in launcher" : "Hide from launcher"; onChosen: Apps.flip("hidden", menu.appId) }
                MenuRow { icon: "palette"; label: "Name, icon and more"; onChosen: Apps.manage("personalise", menu.appId) }
                MenuRow { icon: "info"; label: "App details"; onChosen: Apps.manage("app", menu.appId) }
                MenuRow { icon: "delete"; label: "Uninstall"; onChosen: Apps.manage("uninstall", menu.appId) }
            }
        }
    }

    Connections { target: Ui; function onQueryChanged() { if (root.open && Ui.query) { input.text = Ui.query; Ui.query = ""; } } }
}
