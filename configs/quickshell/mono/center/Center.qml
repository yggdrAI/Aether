import QtQuick
import Quickshell
import qs.components
import qs.services

// The notification centre: slides in from the right edge
SidePanel {
    id: root
    name: "center"
    property string page: "" // "", settings, or app:<id>
    readonly property string app: page.startsWith("app:") ? page.slice(4) : ""
    property bool direct: false // came to the app's rules from the list, not from the settings
    title: app ? Notifs.group(app)?.app ?? DesktopEntries.byId(app)?.name ?? app : page ? "Notification settings" : "Notifications"
    deep: page !== ""
    onBack: page = app && !direct ? "settings" : ""
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.open }
    extra: [
        BarButton { keys: true; visible: !root.deep && Notifs.history.length > 0; onClicked: Notifs.clearAll(); Label { text: "Clear all"; height: 28; font.pixelSize: 12 } },
        BarButton { keys: true; visible: !root.deep; onClicked: root.page = "settings"; Icon { name: "settings"; size: 17; height: 28 } }
    ]

    Item {
        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
        visible: !root.deep
        Rectangle { // Do Not Disturb and how long
            id: calm
            width: parent.width; height: Notifs.dnd ? 88 : 46; radius: Theme.radius; clip: true
            color: Theme.surface; border { width: 1; color: Notifs.dnd ? Theme.borderBright : Theme.border }
            Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            Icon { x: 14; height: 46; name: Notifs.dnd ? "do_not_disturb_on" : "do_not_disturb_off"; size: 18; fill: Notifs.dnd ? 1 : 0; color: Notifs.dnd ? Theme.accent : Theme.textMuted }
            Label { x: 42; height: 46; text: "Do Not Disturb"; font.pixelSize: 12 }
            Label { anchors { right: sw.left; rightMargin: 10 } height: 46; text: Notifs.dnd ? Notifs.dndText : ""; font.pixelSize: 11; color: Theme.textMuted }
            Switch { id: sw; y: 12; anchors { right: parent.right; rightMargin: 12 } on: Notifs.dnd; onToggled: Notifs.toggleDnd() }
            Row {
                x: 12; y: 48; spacing: 6; visible: Notifs.dnd
                function morning(): real { const d = new Date(); if (d.getHours() >= 8) d.setDate(d.getDate() + 1); d.setHours(8, 0, 0, 0); return d.getTime(); }
                PillButton { text: "1 hour"; onClicked: Notifs.setDnd(true, Date.now() + 36e5) }
                PillButton { text: "3 hours"; onClicked: Notifs.setDnd(true, Date.now() + 108e5) }
                PillButton { text: "Until 8:00"; onClicked: Notifs.setDnd(true, parent.morning()) }
                PillButton { text: "Until I turn it off"; onClicked: Notifs.setDnd(true, 0) }
            }
        }
        ListView {
            id: list
            anchors { left: parent.left; right: parent.right; top: calm.bottom; bottom: parent.bottom; topMargin: 8 }
            clip: true; spacing: 10; cacheBuffer: 600; keyNavigationEnabled: false
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: Notifs.groupIds }
            remove: Transition { NumberAnimation { property: "x"; to: 400 * Math.min(1, Theme.travel); duration: Theme.normal; easing.type: Easing.InQuad } NumberAnimation { property: "opacity"; to: 0; duration: Theme.normal } }
            displaced: Transition { NumberAnimation { property: "y"; duration: Theme.slow; easing.type: Easing.OutQuint } }
            delegate: NotifGroup { required property int index; transform: Translate { x: root.trail * Math.min(6, index + 1) * 26 } width: list.width; now: clock.date; onSettings: id => { root.direct = true; root.page = "app:" + id; } }
            Component.onCompleted: { const i = Notifs.replyTo ? Notifs.groups.findIndex(g => g.entries.some(e => e.key === Notifs.replyTo)) : -1; if (i > 0) positionViewAtIndex(i, ListView.Beginning); }
            Column {
                anchors.centerIn: parent; spacing: 6; visible: !Notifs.history.length
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "notifications_off"; size: 28; color: Theme.textFaint }
                Label { text: "You're all caught up"; color: Theme.textFaint; font.pixelSize: 12 }
            }
        }
    }
    Flickable {
        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
        visible: root.deep; contentHeight: rules.implicitHeight + 8; boundsBehavior: Flickable.StopAtBounds
        NotifSettings { id: rules; width: parent.width; app: root.app; onPick: id => { root.direct = false; root.page = "app:" + id; } }
    }
}
