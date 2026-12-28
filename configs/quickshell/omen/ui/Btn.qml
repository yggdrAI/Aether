import QtQuick
import qs.components
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property bool strong: false
    property bool danger: false
    property bool on: false
    signal clicked()
    readonly property color tone: danger ? O.hot : O.ink
    implicitWidth: r.width + 24; implicitHeight: 32; radius: 16; opacity: enabled ? 1 : 0.38
    color: strong ? Qt.alpha(tone, m.containsMouse ? 1 : 0.88) : on ? O.ink_(0.9) : danger ? Qt.alpha(O.hot, m.containsMouse ? 0.24 : 0.12) : O.ink_(m.containsMouse ? 0.14 : 0.07); Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
    readonly property color front: strong ? O.black : danger ? "#ff9388" : on ? O.black : O.ink
    Row { id: r; anchors.centerIn: parent; spacing: 7; Icon { visible: !!root.icon; name: root.icon; fill: ["fiber_manual_record", "stop", "play_arrow", "pause"].includes(root.icon) ? 1 : 0; size: 17; height: 18; color: root.front } T { visible: !!root.text; height: 18; text: root.text; color: root.front; font { pixelSize: 12; weight: Font.DemiBold } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
