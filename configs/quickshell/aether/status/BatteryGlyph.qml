import QtQuick
import qs.components
import qs.services

// A solid battery, filled to the real charge; paler with a bolt in it while it is plugged in
Item {
    id: root
    property color color: Theme.text
    implicitWidth: 27; implicitHeight: 13
    Rectangle { id: shell; width: 24; height: 13; radius: 4; color: "transparent"; antialiasing: true; border { width: 1.2; color: Qt.alpha(root.color, 0.5) } }
    Rectangle { x: 25.2; anchors.verticalCenter: shell.verticalCenter; width: 1.8; height: 4.6; radius: 0.9; color: Qt.alpha(root.color, 0.5); antialiasing: true }
    Rectangle {
        x: 2; y: 2; height: 9; width: Math.max(2, 20 * Power.percent / 100); radius: Math.min(2.3, width / 2); antialiasing: true
        color: Qt.alpha(root.color, Power.plugged ? 0.42 : 1)
    }
    Solid { visible: Power.plugged; x: 4.5; y: -1; size: 15; name: "bolt"; color: root.color }
}
