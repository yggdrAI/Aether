import QtQuick
import qs.components

Column {
    id: root
    property alias icon: i.name
    property alias text: t.text
    property bool busy: false
    spacing: 10; width: 340
    Icon { id: i; anchors.horizontalCenter: parent.horizontalCenter; size: 38; color: Theme.textFaint
        RotationAnimation on rotation { running: root.busy && i.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 1100; onRunningChanged: if (!running) i.rotation = 0 } }
    Label { id: t; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.textMuted }
}
