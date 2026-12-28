import QtQuick
import qs.components
// Scrolls, with a thin bar that shows only while it is of use
Flickable {
    id: root
    boundsBehavior: Flickable.StopAtBounds; clip: true; flickDeceleration: 6000; maximumFlickVelocity: 5000
    readonly property bool long_: contentHeight > height + 1
    Rectangle { parent: root; visible: root.long_; anchors.right: parent.right; anchors.rightMargin: 2; width: 3; radius: 2; color: C.ink_(root.moving || hv.hovered ? 0.3 : 0.12); height: Math.max(24, root.height * root.height / Math.max(1, root.contentHeight)); y: root.contentY / Math.max(1, root.contentHeight - root.height) * (root.height - height); Behavior on color { ColorAnimation { duration: Theme.ms(200) } } }
    HoverHandler { id: hv }
}
