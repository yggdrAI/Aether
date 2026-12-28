import QtQuick
import Quickshell
import qs.components
import qs.services

// The one popup of the status bar. Every icon has a page in it, so two can never lie over each other;
// going from icon to icon it changes in place.
Overlay {
    id: root
    name: "flyout"
    exclusiveKeys: false
    enter: 230; leave: 160
    screen: Ui.flyoutScreen ?? Quickshell.screens[0]
    // As wide as the display: it can stand under anything. Only the card takes clicks.
    anchors { top: true; left: true; right: true }
    margins.top: 45
    implicitHeight: Math.min(680, (screen?.height ?? 1080) - 60)
    mask: Region { item: card }
    onOpenChanged: if (open) card.forceActiveFocus()
    readonly property var pages: ({ media, mic, audio, wifi, bluetooth, battery, quick, calendar })

    Glass {
        id: card
        part: "popovers"
        focus: true; clipContent: true; radius: 20
        Keys.onEscapePressed: Ui.close()
        Keys.onLeftPressed: view.item?.turn?.(-1)
        Keys.onRightPressed: view.item?.turn?.(1)
        // Centred under its icon, but never closer than 12px to the edge of the display
        x: Math.round(Math.max(12, Math.min(root.width - width - 12, Ui.flyoutX - width / 2)))
        y: 6
        width: 312; height: Math.min(root.height - 46, view.implicitHeight + 28)
        opacity: root.progress
        // Grows out of the icon that was clicked
        transform: Scale { origin.x: Ui.flyoutX - card.x; origin.y: -17; xScale: 1 - 0.08 * root.away; yScale: xScale }
        Behavior on x { enabled: root.progress > 0.5 && Math.abs(Ui.flyoutX - card.x) < 700; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        Behavior on height { enabled: root.progress > 0.5; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutQuint } }
        Flickable {
            anchors { fill: parent; margins: 14 }
            contentHeight: view.implicitHeight; interactive: contentHeight > height + 1; boundsBehavior: Flickable.StopAtBounds; clip: interactive
            Loader {
                id: view
                width: parent.width
                sourceComponent: root.pages[Ui.flyout] ?? null
                onLoaded: fade.restart()
                NumberAnimation { id: fade; target: view; property: "opacity"; from: 0; to: 1; duration: Theme.ms(180) }
            }
        }
    }
    Component { id: media; MediaPage { active: root.open } }
    Component { id: mic; MicPage {} }
    Component { id: audio; SoundPage {} }
    Component { id: wifi; WifiPage { active: root.open } }
    Component { id: bluetooth; BluetoothPage { active: root.open } }
    Component { id: battery; BatteryPage {} }
    Component { id: quick; QuickPage {} }
    Component { id: calendar; CalendarPage {} }
}
