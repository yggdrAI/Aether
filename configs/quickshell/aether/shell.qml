//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import qs.bar
import qs.dock
import qs.island
import qs.launcher
import qs.center
import qs.control
import qs.overlays
import qs.status
import qs.snap
import qs.tasks
import qs.motion
import qs.services

ShellRoot {
    id: root
    readonly property list<var> companions: [...bars.instances, ...docks.instances, ...overBars.instances, ...overDocks.instances]
    // The wallpaper is drawn by its own service: ~/.config/quickshell/aether-wall
    Variants { id: bars; model: Quickshell.screens; Bar {} }
    Variants { id: docks; model: Quickshell.screens; Dock {} }
    // Immersive mode (Super+F11): a second pair above the window, only while there is one.
    // Moving the first pair up does not work: Hyprland stops drawing it as soon as a window
    // covers the screen, and then it never gets to change layer.
    readonly property var immersive: Quickshell.screens.filter(s => Immersive.on(s.name))
    // Its status bar is left out unless Settings.overBar asks for it: the window has the display to itself.
    Variants { id: overBars; model: Settings.overBar ? root.immersive : []; Bar { immersive: true } }
    Variants { id: overDocks; model: root.immersive; Dock { immersive: true } }
    IpcHandler { target: "calendar"; function toggle(): void { Ui.toggleFlyout("calendar", Ui.here().width - 45); } }
    // Built when opened, released shortly after closing, so they cost nothing idle
    component OnDemand: LazyLoader {
        id: loader
        required property string panel
        readonly property bool wanted: Ui.panel === panel
        property bool linger: false
        readonly property Timer release: Timer { interval: 1500; onTriggered: loader.linger = false }
        onWantedChanged: { if (wanted) { release.stop(); linger = true; } else release.restart(); }
        active: wanted || linger
    }
    OnDemand { panel: "launcher"; Launcher { companions: root.companions } }
    OnDemand { panel: "flyout"; Flyout { companions: root.companions } }
    OnDemand { panel: "menu"; TrayMenu { companions: root.companions } }
    OnDemand { panel: "center"; Center { companions: root.companions } }
    OnDemand { panel: "control"; Control { companions: root.companions } }
    OnDemand { panel: "session"; Session { companions: root.companions } }
    OnDemand { panel: "clipboard"; ClipboardPanel {} }
    OnDemand { panel: "keys"; Shortcuts {} }
    // Snap layouts: each part exists only while it is needed
    component Brief: LazyLoader {
        id: brief
        required property bool wanted
        property bool linger: false
        readonly property Timer release: Timer { interval: 1500; onTriggered: brief.linger = false }
        onWantedChanged: { if (wanted) { release.stop(); linger = true; } else release.restart(); }
        active: wanted || linger
    }
    Brief { wanted: Snap.menu !== null; SnapMenu {} }
    Brief { wanted: Snap.zone !== ""; SnapZone {} }
    Brief { wanted: Snap.assist !== null; SnapAssist {} }
    // Alt+Tab and Super+Tab, one overview for each display
    Brief { wanted: Tasks.switching; Switcher {} }
    Brief { wanted: Tasks.overview; Scope { Variants { model: Quickshell.screens; Overview {} } } }
    readonly property bool night: NightLight.active // built at the start, so that it comes back after a restart
    Skin {}
    MotionLink {}
    Ghosts { docks: docks.instances }
    LockNotes {}
    // The island shows levels and notifications; without it these two do
    LazyLoader { active: !Island.notes; Toasts {} }
    LazyLoader { active: !Island.on; Osd {} }
    Variants { model: Island.on ? Quickshell.screens : []; Pill {} }
    Polkit { id: polkit }
    Ipc { polkit: polkit }
}
