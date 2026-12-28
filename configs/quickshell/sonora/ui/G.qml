import QtQuick
import qs.components
// A round button that is only its sign
Item {
    id: root
    property string icon: ""
    property int size: 22
    property bool on: false
    property bool solid: false      // the one button that matters most
    property bool fill: true
    property string hint: ""
    signal clicked()
    signal secondary()
    implicitWidth: size + 16; implicitHeight: size + 16; opacity: enabled ? 1 : 0.3
    activeFocusOnTab: true; Keys.onReturnPressed: clicked()
    Rectangle { anchors.fill: parent; radius: width / 2; color: root.solid ? O.ink : O.ink_(m.containsMouse || root.activeFocus ? 0.12 : 0); scale: m.pressed ? 0.92 : root.solid && m.containsMouse ? 1.05 : 1; Behavior on scale { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } } Behavior on color { ColorAnimation { duration: Theme.ms(140) } } }
    Icon { anchors.centerIn: parent; name: root.icon; size: root.size; fill: root.fill ? 1 : 0; color: root.solid ? O.dark : root.on || m.containsMouse ? O.ink : O.dim }
    Rectangle { visible: root.on && !root.solid; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 } width: 4; height: 4; radius: 2; color: O.ink }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => e.button === Qt.RightButton ? root.secondary() : root.clicked() }
    Rectangle { z: 9; visible: opacity > 0; opacity: root.hint && m.containsMouse && late.done ? 1 : 0; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: 4 } width: h.implicitWidth + 16; height: 24; radius: 8; color: "#f01b1c20"; Behavior on opacity { NumberAnimation { duration: Theme.ms(120) } } T { id: h; anchors.centerIn: parent; text: root.hint; font.pixelSize: 11 } }
    Timer { id: late; property bool done: false; interval: 500; running: m.containsMouse; onRunningChanged: if (!running && !m.containsMouse) done = false; onTriggered: done = true }
}
