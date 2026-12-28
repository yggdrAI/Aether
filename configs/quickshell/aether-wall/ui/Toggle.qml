import QtQuick
import qs.components

Rectangle {
    id: root
    property bool on: false
    signal toggled()
    implicitWidth: 38; implicitHeight: 22; radius: 11
    color: on ? Theme.text : Theme.ink(0.14)
    border { width: activeFocus ? 2 : 0; color: Theme.textMuted }
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled()
    Behavior on color { ColorAnimation { duration: Theme.normal } }
    Rectangle { y: 3; x: root.on ? 19 : 3; width: 16; height: 16; radius: 8; color: root.on ? Theme.inverse : Theme.text; Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } } }
    MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: root.toggled() }
}
