pragma Singleton
import QtQuick
import Quickshell

// Where the window is, and what lies on top of it
Singleton {
    id: root
    property string page: "overview"
    property string app: ""        // opened application
    property string tab: "about"
    property string item: ""       // opened catalogue entry on Discover
    property string search: ""     // carried to the next page
    property var review: null      // plan waiting for approval
    property var iconFor: null     // { id, name, done }
    property var shortcut: null    // { id?, parent?, ... } being edited
    property string logOf: ""
    property bool thinking: false
    property bool jobOpen: false
    property string message: ""
    property bool bad: false
    readonly property var sections: [
        ["overview", "space_dashboard", "Overview"], ["apps", "apps", "Applications"], ["discover", "explore", "Discover"], ["updates", "deployed_code_update", "Updates"], null,
        ["packages", "package_2", "Packages"], ["aur", "groups", "AUR"], ["flatpak", "layers", "Flatpak"], ["appimages", "draft", "AppImages"], null,
        ["dock", "dock_to_bottom", "Dock"], ["launcher", "grid_view", "Launcher"], ["looks", "palette", "Icons and backups"], null,
        ["storage", "hard_drive", "Storage"], ["health", "monitor_heart", "Health"], ["startup", "rocket_launch", "Startup"], ["activity", "history", "Activity"], ["settings", "tune", "Settings"]]
    function go(name: string): void { if (sections.some(s => s && s[0] === name)) { app = ""; item = ""; page = name; } }
    function open(id: string, part: string): void { tab = part || "about"; app = id; }
    function find(where: string, text: string): void { search = text; go(where); }
    function say(text: string, isBad: bool): void { message = text; bad = isBad ?? false; hush.interval = Math.max(3500, text.length * 70); hush.restart(); }
    Timer { id: hush; onTriggered: root.message = "" }
}
