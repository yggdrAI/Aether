import QtQuick
import qs.components
Item {
    id: root
    property real value: 0 // 0 to 1
    property color color: O.acc
    property bool marks: false
    property Glide gl: Glide { to: Math.max(0, Math.min(1, root.value || 0)); least: 0.03 }
    implicitHeight: 4
    Rectangle { anchors.fill: parent; radius: height / 2; color: O.ink_(0.09) }
    Rectangle { height: parent.height; radius: height / 2; width: Math.max(root.value > 0.002 ? height : 0, root.width * root.gl.value); color: root.color; Behavior on color { ColorAnimation { duration: Theme.ms(400) } } }
}
