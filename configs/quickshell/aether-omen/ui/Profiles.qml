import QtQuick
import qs.core
import qs.components
// Quick switch, always in sight
Row {
    id: root
    property bool names: true
    spacing: 4
    Repeater { model: D.profiles; Rectangle { id: p; required property var modelData; readonly property bool on: D.profile.id === modelData[0]; width: root.names ? n.implicitWidth + 46 : 40; height: 36; radius: 18; color: on ? O.ink_(0.92) : m.containsMouse ? O.ink_(0.1) : "transparent"; Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
        Icon { x: root.names ? 12 : 11; height: 36; name: p.modelData[2]; size: 18; color: p.on ? O.black : O.dim }
        T { id: n; visible: root.names; x: 36; height: 36; text: p.modelData[1]; color: p.on ? O.black : O.dim; font { pixelSize: 12; weight: Font.DemiBold } }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: D.send({ do: "profile", id: p.modelData[0] }) } } }
}
