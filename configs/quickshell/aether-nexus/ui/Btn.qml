import QtQuick
import qs.components
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property string key: ""
    property bool strong: false
    property bool danger: false
    property bool flat: false
    property bool small: false
    readonly property color fg: strong && enabled ? C.night : danger && !strong ? C.hot : C.ink
    signal clicked()
    implicitWidth: r.width + (small ? 16 : 24); implicitHeight: small ? 26 : 32; radius: small ? 8 : 10; opacity: enabled ? 1 : 0.5
    color: strong && enabled ? (danger ? Qt.alpha(C.hot, m.containsMouse ? 1 : 0.9) : C.ink_(m.containsMouse ? 1 : 0.92)) : C.ink_(m.containsMouse ? 0.15 : flat ? 0 : 0.08); scale: m.pressed ? 0.98 : 1; Behavior on scale { Ease { duration: C.quick } } Behavior on color { ColorAnimation { duration: C.quick } }
    Row { id: r; anchors.centerIn: parent; spacing: 7
        Icon { visible: root.icon; name: root.icon; size: root.small ? 15 : 17; height: 18; color: root.fg } T { visible: root.text; height: 18; text: root.text; color: root.fg; font { pixelSize: 12; weight: Font.Medium } } T { visible: root.key; height: 18; text: root.key; color: Qt.alpha(root.fg, 0.6); font.pixelSize: 11 } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
