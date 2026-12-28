import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.center

// Quick settings: opens from the top right, under the status icons
SidePanel {
    id: root
    name: "control"
    drops: true
    readonly property string page: Ui.section
    readonly property var names: ({ wifi: "Wi-Fi", bluetooth: "Bluetooth", audio: "Sound", display: "Display", vpn: "VPN", look: "Appearance", capture: "Capture" })
    title: names[page] ?? "Control Center"
    deep: page !== ""
    onBack: Ui.section = ""
    wish: view.item ? view.item.implicitHeight + 8 : 300
    note: page === "vpn" || page === "" && Vpn.note ? Vpn.note : page === "display" ? Displays.note : page === "capture" ? Recorder.note : ""
    extra: [
        BarButton { keys: true; visible: !root.deep; onClicked: { Ui.close(); Panels.lock(); } Icon { name: "lock"; size: 16; height: 28 } },
        BarButton { keys: true; visible: !root.deep; onClicked: Ui.show("session"); Icon { name: "power_settings_new"; size: 17; height: 28 } }
    ]
    onOpenChanged: if (!open && Displays.trial) Displays.back()

    Wave { id: wave; amount: root.open ? root.trail : 0 }
    Flickable {
        id: scroller
        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
        contentHeight: view.height + 8; boundsBehavior: Flickable.StopAtBounds
        // The keyboard may walk to something below the edge
        readonly property Item spot: root.body.Window.activeFocusItem
        onSpotChanged: {
            if (!spot || spot === root.body) return; let p = spot; while (p && p !== view) p = p.parent; if (!p) return;
            const y = spot.mapToItem(view, 0, 0).y; if (y - 8 < contentY) contentY = Math.max(0, y - 8); else if (y + spot.height + 8 > contentY + height) contentY = Math.min(contentHeight - height, y + spot.height + 8 - height);
        }
        Loader {
            id: view
            width: parent.width
            sourceComponent: ({ wifi, bluetooth, audio, display, vpn, look, capture })[root.page] ?? main
            onLoaded: { wave.take(item); scroller.contentY = 0; appear.restart(); if (root.open) root.body.forceActiveFocus(); }
            ParallelAnimation {
                id: appear
                NumberAnimation { target: view; property: "opacity"; from: 0; to: 1; duration: Theme.normal }
                NumberAnimation { target: view; property: "x"; from: root.progress < 0.5 ? 0 : (root.deep ? 28 : -28) * Math.min(1, Theme.travel); to: 0; duration: Theme.slow; easing.type: Easing.OutQuint }
            }
        }
    }
    Component { id: main; MainPage { active: root.open; onGo: p => Ui.section = p } }
    Component { id: wifi; Column { spacing: 6; Item { width: parent.width; height: 34; Label { x: 4; height: 34; text: Net.summary; font.pixelSize: 12; color: Theme.textMuted } Switch { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } on: Net.wifiOn; onToggled: Net.toggleWifi() } } WifiList { width: parent.width; active: root.open } } }
    Component { id: bluetooth; Column { spacing: 6; Item { width: parent.width; height: 34; Label { x: 4; height: 34; text: !Net.btOn ? "Off" : Net.btConnected.length ? Net.btConnected.length + " connected" : "Looking for devices"; font.pixelSize: 12; color: Theme.textMuted } Switch { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } on: Net.btOn; onToggled: if (Net.adapter) Net.adapter.enabled = !Net.adapter.enabled } } BluetoothList { width: parent.width; active: root.open } } }
    Component { id: audio; AudioPage { active: root.open } }
    Component { id: display; DisplayPage {} }
    Component { id: vpn; VpnPage { active: root.open } }
    Component { id: look; LookPage {} }
    Component { id: capture; CapturePage { onShoot: kind => { Ui.close(); Panels.after(kind); } } }
}
