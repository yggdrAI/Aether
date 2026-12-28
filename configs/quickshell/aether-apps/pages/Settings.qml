import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    readonly property var s: Store.settings
    property var src: null
    function load(): void { Api.call("sources", null, r => src = r); }
    Component.onCompleted: load()
    Connections { target: Api; function onChanged() { root.load(); } }
    component Flip: Toggle { property string path; on: { let v = root.s; for (const k of path.split(".")) v = v?.[k]; return v ?? false; } onToggled: Store.set(path, !on) }
    Card { Head { text: "Installing and updating" }
        Line { title: "Preferred source"; note: "Listed first when an app is available from several"; Choice { options: [["repo", "Repositories"], ["flatpak", "Flatpak"]]; value: root.s?.source; onPicked: v => Store.set("source", v) } }
        Line { title: "Look for updates"; note: "A short background check that then exits. Nothing is installed by itself."; Choice { options: [["daily", "Daily"], ["weekly", "Weekly"], ["never", "Only by hand"]]; value: root.s?.check; onPicked: v => Store.set("check", v) } }
        Line { title: "Mark security fixes"; note: "Compares versions with the Arch Security Tracker"; Flip { path: "security" } }
        Line { title: "Show Arch news before updating"; Flip { path: "news" } }
        Line { title: "Packages downloaded at once"; note: "In pacman.conf"; Choice { options: [[1, "1"], [5, "5"], [10, "10"], [15, "15"]]; value: root.src?.parallel; onPicked: v => Api.plan("sources.parallel", { n: v }) } }
        Line { title: "Versions kept when cleaning the package cache"; Choice { options: [[1, "1"], [2, "2"], [3, "3"]]; value: root.s?.keepVersions; onPicked: v => Store.set("keepVersions", v) } } }
    Card { Head { text: "Notifications" }
        Line { title: "Updates are available"; Flip { path: "notify.updates" } } Line { title: "Security updates"; Flip { path: "notify.security" } } Line { title: "An operation finished"; Flip { path: "notify.finished" } } Line { title: "An operation failed"; Flip { path: "notify.failed" } } Line { title: "A restart is needed"; Flip { path: "notify.restart" } }
        Line { title: "Tell me about updates"; Choice { options: [["changes", "Only when there are new ones"], ["always", "At every check"]]; value: root.s?.notifyEvery; onPicked: v => Store.set("notifyEvery", v) } } }
    Card { visible: !!root.src; spacing: 2; Head { text: "Repositories" } Note { text: "Where pacman gets packages. The order decides which version wins, so it is not changed here."; color: Theme.textFaint }
        Repeater { model: root.src?.repos ?? []; Row2 { id: r; required property var modelData; x: -8; width: parent.width + 16; clickable: false; symbol: "dns"; title: modelData.name; note: modelData.on ? `${modelData.packages.toLocaleString(Qt.locale(), "f", 0)} packages, ${modelData.servers} servers, lists from ${Api.when(modelData.synced).toLowerCase()}` : "Off"; Source { anchors.verticalCenter: parent.verticalCenter; origin: r.modelData.origin } Chip { visible: r.modelData.origin === "other"; icon: "delete"; danger: true; onClicked: Api.plan("sources.remove", { name: r.modelData.name }) } Toggle { anchors.verticalCenter: parent.verticalCenter; on: r.modelData.on; onToggled: Api.plan("sources.toggle", { name: r.modelData.name, on: !on }) } } }
        Row { spacing: 6; topPadding: 8; Field { id: rn; width: 130; hint: "Name" } Field { id: ru; width: 320; hint: "https:// address with $repo and $arch" } Chip { implicitHeight: 32; danger: true; icon: "add"; text: "Add repository"; onClicked: Api.plan("sources.add", { name: rn.current.trim(), server: ru.current.trim() }) } }
        Row { topPadding: 8; Chip { icon: "speed"; text: "Find the fastest servers"; onClicked: Api.plan("sources.mirrors") } } }
    Card { Head { text: "AUR and Flatpak" }
        Line { title: "Use the AUR"; note: "Community packages, always reviewed by you first"; Flip { path: "aur.enabled" } }
        Line { title: "Build AUR packages with"; note: Store.tools.aur ? `${Store.tools.aur} is installed` : "No helper is installed. makepkg works without one."; Row { spacing: 6; Choice { options: [["auto", "Automatic"], ["paru", "paru"], ["yay", "yay"], ["none", "makepkg"]]; value: root.s?.aur.helper; onPicked: v => Store.set("aur.helper", v) } Chip { visible: !Store.tools.aur; icon: "download"; text: "Install paru"; onClicked: Api.plan("plan.setup", { what: "paru" }) } } }
        Line { title: "Flatpak sources"; Chip { text: "Manage"; onClicked: Nav.go("flatpak") } } }
    Card { Head { text: "Discover" } Line { title: "Show ratings"; note: "From GNOME's review service"; Flip { path: "ratings" } } Line { title: "Load screenshots"; note: "From each project's own server, when you open an app"; Flip { path: "screenshots" } } }
    Card { Head { text: "Look" } Line { title: "Theme"; note: "Shared by the whole desktop. Dynamic follows the wallpaper."; Choice { options: Theme.modes; value: Theme.mode; onPicked: v => Theme.setMode(v) } } Line { title: "Launcher categories"; Chip { text: "Edit"; onClicked: Nav.go("launcher") } } }
    Card { Head { text: "Logs" } Line { title: "Keep operation logs for"; Choice { options: [[30, "30 days"], [90, "90 days"], [365, "A year"]]; value: root.s?.logDays; onPicked: v => Store.set("logDays", v) } } Line { title: "Log folder"; note: "~/.local/state/aether-apps/logs"; Chip { icon: "folder_open"; text: "Open"; onClicked: Store.openPath(Quickshell.env("HOME") + "/.local/state/aether-apps/logs") } } }
}
