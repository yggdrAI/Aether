import QtQuick
import qs.core
import qs.components
// A setting that is on or off
Item {
    id: root
    property string key
    property string title
    property string note: ""
    property bool on: D.conf[key] ?? false
    signal flipped(bool v)
    width: parent?.width ?? 300; height: note ? 46 : 34
    T { width: parent.width - 60; height: root.note ? 24 : parent.height; text: root.title }
    T { visible: !!root.note; y: 22; width: parent.width - 60; height: 18; text: root.note; color: O.faint; font.pixelSize: 11 }
    Rectangle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 40; height: 23; radius: 12; opacity: root.enabled ? 1 : 0.4; color: root.on ? O.ink_(0.92) : O.ink_(0.13); Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
        Rectangle { x: root.on ? 20 : 3; y: 3; width: 17; height: 17; radius: 9; color: root.on ? O.black : O.ink; Behavior on x { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } } }
        MouseArea { anchors { fill: parent; margins: -4 } onClicked: root.key ? D.set(root.key, !root.on) : root.flipped(!root.on) } }
}
