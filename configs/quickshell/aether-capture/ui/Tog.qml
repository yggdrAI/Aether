import QtQuick
Rectangle {
    id: root
    property bool on: false
    signal flipped(bool v)
    implicitWidth: 40; implicitHeight: 24; radius: 12; color: on ? O.acc : O.ink_(0.14); opacity: enabled ? 1 : 0.4; activeFocusOnTab: true; border { width: activeFocus ? 1.5 : 0; color: O.ink } Behavior on color { ColorAnimation { duration: O.ms(150) } }
    Rectangle { x: root.on ? 19 : 3; y: 3; width: 18; height: 18; radius: 9; color: root.on ? O.black : O.ink; Behavior on x { NumberAnimation { duration: O.ms(170); easing.type: Easing.OutCubic } } }
    MouseArea { anchors.fill: parent; onClicked: root.flipped(!root.on) } Keys.onSpacePressed: root.flipped(!on)
}
