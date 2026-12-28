import QtQuick
import qs.components
// Setting with a switch: what it does in plain words
Item {
    id: root
    property string title: ""
    property string sub: ""
    property bool on: false
    signal flipped(bool v)
    implicitHeight: Math.max(52, c.height + 20); activeFocusOnTab: true; Keys.onSpacePressed: flipped(!on)
    Column { id: c; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 66; spacing: 3; T { width: parent.width; text: root.title; font { pixelSize: 14; weight: Font.DemiBold } } T { visible: root.sub; width: parent.width; text: root.sub; color: O.dim; font.pixelSize: 12; wrapMode: Text.Wrap } }
    Rectangle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 42; height: 24; radius: 12; color: root.on ? O.ink : O.ink_(0.14); border { width: root.activeFocus ? 2 : 0; color: O.dim } Behavior on color { ColorAnimation { duration: Theme.ms(180) } } Rectangle { y: 3; x: root.on ? 21 : 3; width: 18; height: 18; radius: 9; color: root.on ? O.dark : O.ink; Behavior on x { NumberAnimation { duration: Theme.ms(200); easing.type: Easing.OutCubic } } } }
    MouseArea { anchors.fill: parent; onClicked: root.flipped(!root.on) }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: O.line }
}
