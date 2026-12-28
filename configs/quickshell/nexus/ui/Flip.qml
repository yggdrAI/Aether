import QtQuick
import qs.core
import qs.components
// On or off
Item {
    id: root
    property string path: ""
    property string title
    property string note: ""
    property bool on: path ? N.at(path) === true : false
    signal flipped(bool v)
    width: parent?.width ?? 300; height: note ? 44 : 34
    T { width: parent.width - 60; height: root.note ? 24 : parent.height; text: root.title }
    T { visible: root.note; y: 23; width: parent.width - 60; height: 17; text: root.note; color: C.faint; font.pixelSize: 12 }
    Rectangle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 40; height: 23; radius: 12; color: root.on ? C.ink_(0.92) : C.ink_(0.13); Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
        Rectangle { x: root.on ? 20 : 3; y: 3; width: 17; height: 17; radius: 9; color: root.on ? C.night : C.ink; Behavior on x { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } } } }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.path) N.set(root.path, !root.on); root.flipped(!root.on); } }
}
