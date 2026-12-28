import QtQuick
import qs.components
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property bool strong: false
    signal clicked()
    implicitWidth: r.width + 30; implicitHeight: 36; radius: 18; opacity: enabled ? 1 : 0.4; activeFocusOnTab: true; Keys.onReturnPressed: clicked()
    color: strong ? O.ink_(m.containsMouse ? 1 : 0.92) : O.ink_(m.containsMouse || activeFocus ? 0.17 : 0.08); scale: m.pressed ? 0.97 : 1
    Behavior on color { ColorAnimation { duration: Theme.ms(140) } } Behavior on scale { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutCubic } }
    Row { id: r; anchors.centerIn: parent; spacing: 7; Icon { visible: root.icon; name: root.icon; size: 18; height: 18; fill: 1; color: root.strong ? O.dark : O.ink } T { visible: root.text; height: 18; text: root.text; color: root.strong ? O.dark : O.ink; font.weight: Font.DemiBold } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
