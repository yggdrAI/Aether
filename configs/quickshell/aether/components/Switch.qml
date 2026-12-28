import QtQuick

Rectangle {
    id: root
    property bool on: false
    property color tint: Theme.accent
    signal toggled()
    width: 38; height: 22; radius: 11
    color: on ? tint : Theme.ink(0.2)
    opacity: enabled ? 1 : 0.4
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: toggled()
    Behavior on color { ColorAnimation { duration: Theme.normal } }
    Ring {}
    Rectangle {
        y: 3; x: root.on ? 19 : 3; width: mouse.pressed ? 18 : 16; height: 16; radius: 8; color: root.on ? Theme.accentInk : Theme.text
        Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.give } }
        Behavior on width { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea { id: mouse; anchors.fill: parent; onClicked: root.toggled() }
}
