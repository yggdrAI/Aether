import QtQuick
import qs.components
import qs.core

Rectangle {
    id: root
    color: Theme.glass; focus: true
    readonly property bool covered: !!Nav.edit || !!Nav.plan || !!Nav.backup
    readonly property var files: ({ overview: "Overview", shortcuts: "Shortcuts", apps: "Apps", conflicts: "Conflicts", test: "Test", profiles: "Profiles", history: "History", sources: "Sources" })
    Shortcut { sequence: "Escape"; enabled: !root.covered && !(page.item?.capturing ?? false); onActivated: { if (Nav.sel) Nav.sel = ""; else if (Nav.search) { Nav.search = ""; find.input.text = ""; } else Qt.quit(); } }
    Shortcut { sequences: ["Ctrl+F", "/"]; enabled: !root.covered && !find.input.activeFocus && Nav.page !== "test"; onActivated: find.input.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+N"; enabled: !root.covered; onActivated: Nav.edit = { mode: "new" } }
    Shortcut { sequence: "Ctrl+Z"; enabled: !root.covered && !find.input.activeFocus; onActivated: Store.change("undo", null) }
    Connections { target: Nav; function onSearchChanged() { if (find.current !== Nav.search) find.input.text = Nav.search; } function onPageChanged() { if (Nav.page !== "shortcuts" && Nav.search) Nav.search = ""; } }
    Column {
        x: 14; y: 20; width: 186; spacing: 2
        Label { x: 10; height: 38; text: "Aether Keys"; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }
        Item { width: 1; height: 6 }
        Repeater {
            model: Nav.sections
            Rectangle {
                id: entry
                required property var modelData
                readonly property bool on: modelData !== null && modelData[0] === Nav.page
                readonly property int badge: modelData?.[0] === "conflicts" ? (Store.stats.clash ?? 0) + (Store.stats.broken ?? 0) : 0
                width: 186; height: modelData ? 33 : 11; radius: 10
                color: on ? Theme.surfaceActive : tap.containsMouse && modelData ? Theme.surfaceHover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Rectangle { visible: !entry.modelData; x: 10; y: 5; width: 166; height: 1; color: Theme.border }
                Icon { x: 10; height: 33; visible: !!entry.modelData; name: entry.modelData?.[1] ?? ""; size: 18; fill: entry.on ? 1 : 0; color: entry.on ? Theme.text : Theme.textMuted }
                Label { x: 38; height: 33; visible: !!entry.modelData; text: entry.modelData?.[2] ?? ""; color: entry.on ? Theme.text : Theme.textMuted }
                Rectangle { visible: entry.badge > 0; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } height: 18; width: Math.max(18, badge.implicitWidth + 10); radius: 9; color: Theme.accent; Label { id: badge; anchors.centerIn: parent; text: entry.badge; font.pixelSize: 11; color: Theme.accentInk } }
                MouseArea { id: tap; anchors.fill: parent; enabled: !!entry.modelData; hoverEnabled: true; onClicked: Nav.go(entry.modelData[0]) }
            }
        }
    }
    Rectangle { x: 14; width: 186; height: 52; anchors { bottom: parent.bottom; bottomMargin: 16 } radius: 12; color: prof.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border } visible: Store.ready
        Label { x: 12; y: 8; text: "Profile"; color: Theme.textFaint; font.pixelSize: 11 } Label { x: 12; y: 25; width: 162; text: Store.profile.title } MouseArea { id: prof; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.go("profiles") } }
    Rectangle { x: 212; width: 1; height: parent.height; color: Theme.border }
    Item {
        id: main
        x: 232; y: 20; width: parent.width - x - 20; height: parent.height - 36
        Label { height: 34; text: Nav.sections.find(s => s && s[0] === Nav.page)[2]; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }
        Row { anchors { right: parent.right; rightMargin: 96 } spacing: 8 // the window buttons are in the corner
            Field { id: find; width: 330; implicitHeight: 34; icon: "search"; hint: "Search, or ask: how do I move a window?"; onCurrentChanged: { if (current === Nav.search) return; Nav.search = current; if (current && Nav.page !== "shortcuts") { Nav.filter = "all"; Nav.cat = ""; Nav.app = ""; Nav.page = "shortcuts"; } }
                Keys.onPressed: e => { if (e.key === Qt.Key_Down && page.item?.step) { page.item.step(1); e.accepted = true; } else if (e.key === Qt.Key_Up && page.item?.step) { page.item.step(-1); e.accepted = true; } else if (e.key === Qt.Key_Escape) { if (current) input.text = ""; else root.forceActiveFocus(); e.accepted = true; } } }
            Chip { implicitHeight: 34; on: true; icon: "add"; text: "New shortcut"; onClicked: Nav.edit = { mode: "new" } } }
        Loader { id: page; anchors { fill: parent; topMargin: 48 } active: Store.ready; source: Qt.resolvedUrl(`../pages/${root.files[Nav.page]}.qml`); onLoaded: { item.opacity = 0; rise.restart(); }
            NumberAnimation { id: rise; target: page.item; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic } }
        Empty { anchors.centerIn: parent; visible: !Store.ready; busy: !Store.failed; icon: Store.failed ? "error" : "progress_activity"; text: Store.failed || "Reading your shortcuts" }
    }
    Editor {}
    PlanSheet {}
    BackupSheet {}
    Rectangle {
        anchors { horizontalCenter: main.horizontalCenter; bottom: parent.bottom; bottomMargin: Nav.message ? 28 : 10 } z: 20
        width: Math.min(main.width - 40, said.implicitWidth + 58 + (Nav.canUndo ? undo.width + 14 : 0)); height: said.height + 20; radius: 14; color: Qt.rgba(Theme.glass.r, Theme.glass.g, Theme.glass.b, 0.98); border { width: 1; color: Nav.bad && Nav.message ? Theme.red : Theme.borderBright }
        opacity: Nav.message ? 1 : 0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        TapHandler { onTapped: Nav.message = "" }
        Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: Nav.bad ? "error" : "check"; size: 18; color: Nav.bad ? Theme.red : Theme.accent }
        Label { id: said; x: 42; y: 10; width: Math.min(implicitWidth, main.width - 110 - (Nav.canUndo ? undo.width + 14 : 0)); wrapMode: Text.Wrap; textFormat: Text.PlainText; text: Nav.message }
        Chip { id: undo; visible: Nav.canUndo; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: "Undo"; onClicked: { Nav.message = ""; Store.change("undo", null); } }
    }
}
