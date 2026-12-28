import QtQuick
import qs.core
import qs.components
// A name and a reading that hang over a part of the scene
Item {
    id: root
    property Item of
    property string part
    property string name
    property string value
    property bool on: true
    readonly property var s: of.spots[part] ?? [0, 0, 0]
    readonly property point p: of.at(s[0], s[1] + Cam.lift * 0.3, s[2])
    x: p.x; y: p.y; opacity: on ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: Theme.ms(220) } }
    Rectangle { x: -0.5; y: -46; width: 1; height: 44; gradient: Gradient { GradientStop { position: 0; color: O.ink_(0.5) } GradientStop { position: 1; color: "transparent" } } }
    Column { x: -width / 2; y: -86; spacing: 0; T { anchors.horizontalCenter: parent.horizontalCenter; text: root.name; color: O.dim; font.pixelSize: 11 } T { anchors.horizontalCenter: parent.horizontalCenter; text: root.value; font { family: O.display; pixelSize: 15; weight: Font.Medium } } }
}
