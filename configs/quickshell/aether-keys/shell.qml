//@ pragma UseQApplication
//@ pragma AppId aether-keys
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.core
import qs.ui

// Aether Keys, the shortcut manager. Runs only while its window is open; shortcuts work without it.
ShellRoot {
    id: root
    property bool quick: Quickshell.env("KEYSTATION_QUICK") === "1"
    property bool opened: true
    function show(page: string, arg: string): void {
        Nav.edit = null; Nav.plan = null; Nav.backup = null;
        if (page === "new") Nav.edit = { mode: "new" }; else if (page === "find") { Nav.go("shortcuts"); Nav.search = arg; } else if (page) Nav.go(page);
    }
    Component.onCompleted: { const p = Quickshell.env("KEYSTATION_PAGE") ?? ""; if (p) { if (p === "new") Qt.callLater(() => show(p, "")); else show(p, Quickshell.env("KEYSTATION_ARG") ?? ""); } }
    IpcHandler {
        target: "aether-keys"
        function open(page: string, arg: string): void { root.quick = false; root.show(page, arg); }
        function quick(): void { root.quick = true; }
        function toggle(quick: bool): void { if (root.quick === quick) Qt.quit(); else root.quick = quick; }
        function close(): void { Qt.quit(); }
        function state(): string { return JSON.stringify({ quick: root.quick, page: Nav.page, sel: Nav.sel, edit: Nav.edit?.mode ?? "", keys: Nav.keys, plan: Nav.plan?.id ?? "", message: Nav.message, bad: Nav.bad, items: Store.items.length, profile: Store.profile.id, search: Nav.search }); }
    }
    LazyLoader {
        active: !root.quick
        FloatingWindow {
            title: "Aether Keys"
            implicitWidth: 1320; implicitHeight: 860; minimumSize: Qt.size(1040, 640); color: "transparent"
            onClosed: Qt.quit()
            Main { anchors.fill: parent; opacity: 0; Component.onCompleted: opacity = 1; Behavior on opacity { NumberAnimation { duration: Theme.slow } } }
        }
    }
    LazyLoader {
        active: root.quick
        FloatingWindow {
            title: "Aether Keys quick view"
            implicitWidth: 620; implicitHeight: 560; minimumSize: Qt.size(460, 360); color: "transparent"
            onClosed: Qt.quit()
            Quick { anchors.fill: parent; opacity: 0; Component.onCompleted: opacity = 1; Behavior on opacity { NumberAnimation { duration: Theme.normal } } onFull: id => { if (id) Nav.open(id); root.quick = false; } }
        }
    }
}
