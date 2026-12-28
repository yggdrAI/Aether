import QtQuick
import qs.components

// Label and value above a hairline that fills with load
BarButton {
    id: root
    property string label
    property string value
    property real level: 0
    Item {
        width: line.width; height: 24
        Row {
            id: line
            spacing: 4
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
            Label { text: root.label; font.pixelSize: 9; font.letterSpacing: 0.6; color: Theme.textFaint; height: 18 }
            Label { text: root.value; font.pixelSize: 12; height: 18 }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width; height: 2; radius: 1; color: Theme.ink(0.10)
            Rectangle {
                height: 2; radius: 1; color: root.level > 0.85 ? Theme.red : root.level > 0.6 ? Theme.accent : Theme.accent
                width: parent.width * Math.max(0, Math.min(1, root.level))
            }
        }
    }
}
