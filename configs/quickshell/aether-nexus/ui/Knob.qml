import QtQuick
import qs.components
// A button of the inspector
Item {
    id: root
    property string text: ""
    property string icon: ""
    property string tip: ""
    property bool danger: false
    signal used()
    width: 34; height: 34; scale: m.pressed ? 0.97 : 1; Behavior on scale { Ease { duration: C.quick } }
    Sheet { anchors.fill: parent; corner: C.rRow; rim: 0.7; density: m.containsMouse ? 0.13 : 0.065; Behavior on density { Ease {} } }
    Icon { visible: !!root.icon; anchors.fill: parent; name: root.icon; size: 18; color: m.containsMouse ? C.ink : C.dim }
    T { visible: !!root.text; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } horizontalAlignment: Text.AlignHCenter; text: root.text; color: root.danger ? C.warm : C.ink; font.weight: Font.Medium }
    Rectangle { visible: opacity > 0; opacity: m.containsMouse && root.tip ? 1 : 0; Behavior on opacity { Ease {} } z: 9; y: -32; x: Math.min(0, root.width - width); width: tt.implicitWidth + 18; height: 26; radius: 7; color: "#f0191c21"; border { width: 1; color: C.ink_(0.1) } T { id: tt; anchors.centerIn: parent; text: root.tip; color: C.dim; font.pixelSize: C.small } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.used() }
}
