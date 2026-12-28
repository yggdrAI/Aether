import QtQuick
import Quickshell
import Quickshell.Widgets
import QtQuick.Effects
import Quickshell.Services.SystemTray
import qs.components
import qs.services
import qs.status

Row {
    id: root
    required property var window
    property color ink: Theme.wallInk
    Repeater {
        model: SystemTray.items
        StatusIcon {
            id: cell
            ink: root.ink
            required property var modelData
            tip: modelData.tooltipTitle || modelData.title || modelData.id
            function menu(): void {
                if (!modelData.hasMenu) return;
                Tips.hide(cell);
                Ui.trayMenu(modelData, cell.centre());
            }
            onClicked: modelData.onlyMenu ? menu() : modelData.activate()
            onSecondary: menu()
            implicitWidth: 32
            IconImage {
                anchors.centerIn: parent
                implicitSize: 17; source: cell.modelData.icon
                layer.enabled: true; layer.smooth: true // grey like the other icons until pointed at
                layer.effect: MultiEffect { saturation: cell.hovered ? 0 : -1; brightness: cell.hovered ? 0 : 0.3; Behavior on saturation { NumberAnimation { duration: Theme.fast } } }
            }
        }
    }
}
