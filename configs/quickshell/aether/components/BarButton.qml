import QtQuick

// Base for every bar module: hover light, press feedback, tooltip, clicks.
Item {
    id: root
    default property alias content: row.data
    property string tip: ""
    property bool active: false
    property int padding: 7
    readonly property bool hovered: mouse.containsMouse
    signal clicked()
    property bool keys: false // reached with the keyboard, in panels
    activeFocusOnTab: keys
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Ring { visible: root.keys && root.activeFocus }
    signal middleClicked()
    signal rightClicked()
    signal scrolled(int steps)

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: 28

    onTipChanged: if (hovered) Tips.show(root, tip)
    onHoveredChanged: hovered ? Tips.show(root, tip) : Tips.hide(root)
    Component.onDestruction: Tips.hide(root)

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSmall
        color: root.active || mouse.pressed ? Theme.surfaceActive : root.hovered ? Theme.surfaceHover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        scale: mouse.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: mouse
        property real wheel: 0
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: e => e.button === Qt.LeftButton ? root.clicked() : e.button === Qt.MiddleButton ? root.middleClicked() : root.rightClicked()
        onWheel: e => {
            wheel += e.angleDelta.y;
            const steps = Math.trunc(wheel / 120);
            if (steps) { wheel -= steps * 120; root.scrolled(steps); }
        }
    }
}
