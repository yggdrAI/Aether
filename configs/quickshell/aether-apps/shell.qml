//@ pragma UseQApplication
//@ pragma AppId aether-apps
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.core
import qs.ui
import qs.pages

// Application manager. Runs only while its window is open; operations continue in the backend.
ShellRoot {
    IpcHandler {
        target: "apps"
        function open(section: string, arg: string): void { root.show(section, arg); }
        function close(): void { Qt.quit(); }
        function state(): string { return JSON.stringify({ page: Nav.page, app: Nav.app, tab: Nav.tab, review: Nav.review?.title ?? "", message: Nav.message, apps: Store.apps.length, jobs: Api.jobs.length }); }
    }
    FloatingWindow {
        id: root
        title: "Applications"
        implicitWidth: 1320; implicitHeight: 840; minimumSize: Qt.size(1000, 620)
        color: "transparent"
        onClosed: Qt.quit()
        function show(section: string, arg: string): void {
            Nav.review = null;
            if (section === "app") { Nav.open(arg, "about"); } else if (section === "personalise") Nav.open(arg, "look");
            else if (section === "uninstall") { Nav.open(arg, "about"); Api.call("app", { id: arg }, a => { if (a.pkg) Api.plan("plan.remove", { pk: [a.pkg] }); else if (a.source === "flatpak") Api.plan("flatpak.uninstall", { ids: [arg] }); }, e => Nav.say(e, true)); }
            else if (section) { if (arg) Nav.search = arg; Nav.go(section); }
        }
        Component.onCompleted: show(Quickshell.env("AETHER_APPS_SECTION") ?? "", Quickshell.env("AETHER_APPS_ARG") ?? "")
        Rectangle {
            id: body
            anchors.fill: parent; color: Theme.glass; focus: true
            opacity: 0; Component.onCompleted: opacity = 1
            Behavior on opacity { NumberAnimation { duration: Theme.slow } }
            Shortcut { sequence: "Escape"; enabled: !Nav.review && !Nav.iconFor && !Nav.shortcut && !Nav.logOf; onActivated: { if (Nav.app) Nav.app = ""; else if (Nav.item) Nav.item = ""; else Qt.quit(); } }
            Shortcut { sequence: "Ctrl+N"; onActivated: Nav.shortcut = {} }
            Column {
                x: 14; y: 20; width: 186; spacing: 2
                Label { x: 10; height: 38; text: "Applications"; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }
                Item { width: 1; height: 6 }
                Repeater {
                    model: Nav.sections
                    Rectangle {
                        id: entry
                        required property var modelData
                        readonly property bool on: modelData !== null && modelData[0] === Nav.page
                        width: 186; height: modelData ? 33 : 11; radius: 10
                        color: on ? Theme.surfaceActive : tap.containsMouse && modelData ? Theme.surfaceHover : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Rectangle { visible: !entry.modelData; x: 10; y: 5; width: 166; height: 1; color: Theme.border }
                        Icon { x: 10; height: 33; visible: !!entry.modelData; name: entry.modelData?.[1] ?? ""; size: 18; fill: entry.on ? 1 : 0; color: entry.on ? Theme.text : Theme.textMuted }
                        Label { x: 38; height: 33; visible: !!entry.modelData; text: entry.modelData?.[2] ?? ""; color: entry.on ? Theme.text : Theme.textMuted }
                        Rectangle { visible: entry.modelData?.[0] === "updates" && Store.updateCount > 0; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } height: 18; width: Math.max(18, badge.implicitWidth + 10); radius: 9; color: Theme.accent; Label { id: badge; anchors.centerIn: parent; text: Store.updateCount; font.pixelSize: 11; color: Theme.accentInk } }
                        MouseArea { id: tap; anchors.fill: parent; enabled: !!entry.modelData; hoverEnabled: true; onClicked: Nav.go(entry.modelData[0]) }
                    }
                }
            }
            Rectangle { x: 212; width: 1; height: parent.height; color: Theme.border }
            Item {
                id: main
                x: 232; y: 20; width: parent.width - x - 20; height: parent.height - 20 - 16 - (jobs.height > 1 ? Math.min(jobs.height, 58) + 12 : 0)
                Label { height: 34; visible: !Nav.app; text: Nav.sections.find(s => s && s[0] === Nav.page)[2]; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }
                Loader {
                    id: page
                    anchors { fill: parent; topMargin: Nav.app ? 0 : 46 }
                    readonly property string want: Nav.app ? "AppPage" : ({ overview: "Overview", apps: "Apps", discover: "Discover", updates: "Updates", packages: "Packages", aur: "Aur", flatpak: "Flatpak", appimages: "AppImages", dock: "Dock", launcher: "Launcher", looks: "Looks", storage: "Storage", health: "Health", startup: "Startup", activity: "Activity", settings: "Settings" })[Nav.page]
                    source: Qt.resolvedUrl(`pages/${want}.qml`)
                    onLoaded: { item.opacity = 0; rise.restart(); }
                    NumberAnimation { id: rise; target: page.item; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
                }
            }
            JobBar { id: jobs; anchors { left: main.left; right: main.right; bottom: parent.bottom; bottomMargin: 16 } }
            Review {}
            LogSheet {}
            ShortcutEditor {}
            IconPicker {}
            Rectangle {
                anchors { horizontalCenter: main.horizontalCenter; bottom: parent.bottom; bottomMargin: Nav.message || Nav.thinking ? 28 + (jobs.height > 1 ? jobs.height + 6 : 0) : 10 } z: 20
                width: Math.min(main.width - 40, said.implicitWidth + 58); height: said.height + 20; radius: 14; color: Qt.rgba(Theme.glass.r, Theme.glass.g, Theme.glass.b, 0.98); border { width: 1; color: Nav.bad && Nav.message ? Theme.red : Theme.borderBright }
                opacity: Nav.message || Nav.thinking ? 1 : 0; visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: Nav.thinking ? "hourglass_top" : Nav.bad ? "error" : "check"; size: 18; color: Nav.bad && !Nav.thinking ? Theme.red : Theme.accent }
                Label { id: said; x: 42; y: 10; width: Math.min(implicitWidth, main.width - 100); wrapMode: Text.Wrap; textFormat: Text.PlainText; text: Nav.thinking ? "Working out what would change" : Nav.message }
                TapHandler { onTapped: Nav.message = "" }
            }
        }
    }
}
