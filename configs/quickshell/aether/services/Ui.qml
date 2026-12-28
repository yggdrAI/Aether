pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Shared open/closed state. One panel at a time; opening one closes the rest.
Singleton {
    id: root
    property string panel: ""       // launcher, center, clipboard, session, wallpaper, switcher
    property string section: ""     // page of the control centre: wifi, bluetooth, audio, display, vpn, look, aether-capture
    property string flyout: ""      // status bar menu: media, mic, audio, wifi, bluetooth, battery, quick, calendar
    property real flyoutX: 0        // centre of the icon it belongs to
    property var flyoutScreen: null // the display it was opened on
    property var trayItem: null     // tray icon whose menu is open
    property string query: ""       // text to start the launcher with
    property bool dockPeek: false
    readonly property bool launcherOpen: panel === "launcher"
    readonly property bool centerOpen: panel === "center"
    readonly property bool controlOpen: panel === "control"

    function show(name: string): void { panel = panel === name ? "" : name; }
    function close(): void { panel = ""; }
    function toggleLauncher(): void { show("launcher"); }
    function toggleFlyout(kind: string, x: real): void {
        if (panel === "flyout" && flyout === kind) return close();
        flyoutScreen = here(); flyout = kind; flyoutX = x; panel = "flyout";
    }
    function trayMenu(item: var, x: real): void {
        if (panel === "menu" && trayItem === item) return close();
        flyoutScreen = here(); trayItem = item; flyoutX = x; panel = "menu";
    }
    function here(): var { return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]; }
    function openCenter(part: string): void {
        if (centerOpen) return close();
        panel = "center";
    }
    function openControl(page: string): void {
        if (controlOpen && section === page) return close();
        section = page; panel = "control";
    }
    function peekDock(): void { dockPeek = true; peek.restart(); }
    Timer { id: peek; interval: 2500; onTriggered: root.dockPeek = false }
}
