import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.components
import qs.services
import qs.status

// What is playing at the left; status icons and the time at the right. On nothing, or on a thin piece of glass if set so;
// also over an immersive window (Super+F11). Over a window the icons adapt to it, see Backdrop.qml.
// Workspaces, window title and system load are optional (Settings.barExtras). Every menu is a page of status/Flyout.qml.
PanelWindow {
    id: bar
    required property var modelData
    readonly property bool extras: Settings.barExtras === "always" && !immersive
    property bool immersive: false // the copy that floats over an immersive window
    // Icon colours: the wallpaper's, or whatever reads best on the window underneath
    readonly property bool dark: backdrop.dark
    readonly property color ink: !immersive ? pane.ink : dark ? "#16161a" : "#f4f4f5"
    screen: modelData
    anchors { top: true; left: true; right: true }
    margins { top: 5; left: 12; right: 9 }
    implicitHeight: 32
    color: "transparent"
    WlrLayershell.namespace: immersive ? "aether-bar-over" : "aether-bar"
    WlrLayershell.layer: immersive ? WlrLayer.Overlay : WlrLayer.Top
    exclusionMode: immersive ? ExclusionMode.Ignore : ExclusionMode.Auto // floats: reserves nothing
    // Only the icons take clicks; everything else goes to the window underneath
    mask: Region { item: right; Region { item: left.visible ? left : null } }
    onExtrasChanged: Stats.watch(bar, extras)
    Component.onCompleted: Stats.watch(bar, extras)
    Component.onDestruction: Stats.watch(bar, false)

    Glass {
        id: pane
        part: "bar"; steady: true; own: true; depth: 0; radius: 24
        visible: !bar.immersive
        anchors { fill: right; leftMargin: -8; rightMargin: -5; topMargin: 1; bottomMargin: 1 }
    }
    Glass {
        part: "bar"; steady: true; own: true; depth: 0; radius: 24
        id: leftPane
        visible: left.visible && !bar.immersive
        anchors { fill: left; leftMargin: -5; rightMargin: -8; topMargin: 1; bottomMargin: 1 }
    }
    Loader { active: !bar.immersive && bar.modelData === Quickshell.screens[0]; sourceComponent: Sampler {} }

    Row {
        id: left
        visible: bar.extras || playing.on || playing.opacity > 0.01
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        spacing: Theme.s2
        BarButton {
            visible: bar.extras
            tip: "Applications"
            onClicked: Panels.launcher()
            IconImage {
                implicitSize: 18; source: "file:///usr/share/icons/cachyos.svg"
            }
        }
        Workspaces { visible: bar.extras; anchors.verticalCenter: parent.verticalCenter }
        ActiveWindow { visible: bar.extras; anchors.verticalCenter: parent.verticalCenter; maxWidth: 420 }
        // Over an immersive window it stays with the icons, away from the app's own tabs and menus
        NowPlaying { id: playing; here: !bar.immersive; ink: leftPane.ink; room: Math.min(420, bar.width * 0.28); anchors.verticalCenter: parent.verticalCenter }
    }

    Backdrop {
        id: backdrop
        toplevel: bar.immersive ? Immersive.window(bar.modelData.name) : null
        area: Qt.rect(bar.margins.left + right.x, bar.margins.top, right.width, bar.height)
        screenSize: Qt.size(bar.modelData.width, bar.modelData.height)
    }
    // Glass behind the icons, only while they could not be read without it
    Rectangle {
        readonly property bool on: bar.immersive && backdrop.glass > 0
        anchors { fill: right; leftMargin: -6; rightMargin: -4; topMargin: 1; bottomMargin: 1 }
        radius: height / 2
        color: Qt.alpha(backdrop.tint(backdrop.dark), Math.max(0.42, backdrop.glass))
        border { width: 1; color: backdrop.dark ? Qt.rgba(1, 1, 1, 0.5) : Qt.alpha(Theme.rim, 0.16) }
        opacity: on ? 1 : 0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on color { ColorAnimation { duration: Theme.normal } }
    }

    Row {
        id: right
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        Row {
            visible: bar.extras
            anchors.verticalCenter: parent.verticalCenter
            StatMeter {
                label: "CPU"; value: Math.round(Stats.cpu * 100) + "%"; level: Stats.cpu
                tip: `Processor  ·  ${Math.round(Stats.cpu * 100)}%\nClick for system monitor`
                onClicked: Panels.systemMonitor()
            }
            StatMeter {
                label: "RAM"; value: Math.round(Stats.ram * 100) + "%"; level: Stats.ram
                tip: `Memory  ·  ${Stats.ramUsedGiB.toFixed(1)} GiB used\nClick for system monitor`
                onClicked: Panels.systemMonitor()
            }
            StatMeter {
                readonly property int load: Stats.dgpuAwake ? Stats.dgpu : Stats.igpu
                label: "GPU"; value: `${load}%  ${Stats.dgpuAwake ? Stats.dgpuTemp : Stats.igpuTemp}°`; level: load / 100
                tip: `Radeon 780M  ·  ${Stats.igpu}%  ·  ${Stats.igpuTemp}°C\nRTX 4060  ·  ` + (Stats.dgpuAwake ? `${Stats.dgpu}%  ·  ${Stats.dgpuTemp}°C` : "asleep")
                onClicked: Panels.systemMonitor()
            }
        }
        NowPlaying { here: bar.immersive; ink: bar.ink; room: 260; anchors.verticalCenter: parent.verticalCenter }
        Tray { window: bar; ink: bar.ink }
        StatusIcons { ink: bar.ink }
    }

    Tooltip { bar: bar }
}
