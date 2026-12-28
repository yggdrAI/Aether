import QtQuick
import QtQuick.Effects

// Capsule slider: coloured fill ending in a round knob, icon at the start
Item {
    id: root
    property real value: 0
    property string icon
    property string words: "" // instead of the percentage
    property bool dimmed: false
    property color tint: Theme.accent
    readonly property real travel: width - 2 * height + 6
    readonly property real level: Math.max(0, Math.min(1, value))
    signal moved(real value)
    signal iconClicked()
    activeFocusOnTab: true
    Keys.onLeftPressed: moved(Math.max(0, value - 0.05))
    Keys.onRightPressed: moved(Math.min(1, value + 0.05))
    Keys.onSpacePressed: iconClicked()
    Ring { radius: 19 }
    implicitHeight: 34

    Rectangle {
        anchors.fill: parent
        radius: height / 2; color: Theme.ink(0.11)
        border { width: 1; color: Theme.ink(0.07) }
    }
    Label {
        anchors { right: parent.right; rightMargin: 14 }
        height: parent.height; font.pixelSize: 11; color: Theme.textMuted
        text: root.words || Math.round(root.value * 100) + "%"
        opacity: root.level < 0.76 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
    Rectangle {
        id: fill
        height: parent.height; radius: height / 2
        width: 2 * height - 6 + root.travel * root.level
        color: root.dimmed ? Theme.ink(0.22) : root.tint
        Behavior on width { enabled: !mouse.pressed; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.normal } }
        RectangularShadow { anchors.fill: knob; radius: 14; blur: 7; offset: Qt.vector2d(0, 1); color: Qt.rgba(0, 0, 0, 0.38) }
        Rectangle {
            id: knob
            anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
            width: 28; height: 28; radius: 14; color: root.dimmed ? "#c9c9ce" : "#ffffff"
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        property bool dragging: false
        function go(x: real): void { root.moved(Math.max(0, Math.min(1, (x - 1.5 * height + 3) / root.travel))); }
        onPressed: e => { dragging = e.x > height; if (dragging) go(e.x); }
        onPositionChanged: e => { if (dragging) go(e.x); }
        onClicked: e => { if (!dragging) root.iconClicked(); }
        onWheel: e => root.moved(Math.max(0, Math.min(1, root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
    Loader {
        x: 9; anchors.verticalCenter: parent.verticalCenter
        sourceComponent: root.icon.startsWith("volume_") ? speaker : symbol
        Component { id: speaker; VolumeGlyph { size: 20; level: root.value; muted: root.dimmed; color: root.dimmed ? Theme.text : Theme.accentInk } }
        Component { id: symbol; Icon { name: root.icon; size: 18; fill: 1; color: root.dimmed ? Theme.text : Theme.accentInk } }
    }
}
