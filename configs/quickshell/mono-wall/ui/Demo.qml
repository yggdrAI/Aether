import QtQuick
import qs.components

// A small desk that shows the chosen times and distances: a window opens, moves and goes to the dock
Rectangle {
    id: root
    implicitHeight: 150; radius: 14; color: Theme.ink(0.05); clip: true
    function play(): void { if (Theme.motionOn) show.restart(); }
    readonly property string how: Theme.style("windows")
    readonly property bool still: how === "fade" || how === "none"
    Rectangle { // dock
        id: shelf
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 } width: 132; height: 20; radius: 8; color: Theme.ink(0.08)
        Row { anchors.centerIn: parent; spacing: 8; Repeater { model: 6; Rectangle { required property int index; width: 11; height: 11; radius: 3.5; color: index === 3 ? Theme.accent : Theme.ink(0.3) } } }
    }
    Rectangle {
        id: win
        property real at: 0   // 0 left, 1 right
        property real open: 0 // 0 to 1
        property real down: 0 // to the dock
        readonly property real gx: shelf.x + 85
        width: 150; height: 92; radius: 10; color: Theme.surfaceActive; border { width: 1; color: Theme.borderBright }
        x: { const h = parent.width * (0.2 + 0.42 * at); return h + (gx - h - 75) * down; }
        y: 14 + (root.how === "rise" ? (1 - open) * 60 * Math.min(1, Theme.travel) : 0) + (parent.height - 18 - 14 - 46) * down
        scale: (root.how === "scale" ? 1 - Theme.away("windows", 0.09) * (1 - open) : 1) * (1 - 0.92 * down)
        opacity: Math.min(1, open * 1.5) * Math.min(1, (1 - down) * 2.5); visible: opacity > 0
        Row { x: 9; y: 9; spacing: 4; Repeater { model: 3; Rectangle { width: 6; height: 6; radius: 3; color: Theme.ink(0.35) } } }
        Column { x: 9; y: 28; spacing: 7; Repeater { model: [110, 84, 98]; Rectangle { required property real modelData; width: modelData; height: 5; radius: 2.5; color: Theme.ink(0.16) } } }
    }
    SequentialAnimation {
        id: show
        PropertyAction { target: win; properties: "at,open,down"; value: 0 }
        PauseAnimation { duration: 120 }
        NumberAnimation { target: win; property: "open"; to: 1; duration: Theme.time("windows", 280); easing { type: Easing.BezierSpline; bezierCurve: Theme.give } }
        PauseAnimation { duration: 320 }
        NumberAnimation { target: win; property: "at"; to: 1; duration: root.still ? 1 : Theme.ms(340); easing { type: Easing.BezierSpline; bezierCurve: Theme.give } }
        PauseAnimation { duration: 320 }
        ParallelAnimation {
            NumberAnimation { target: win; property: "down"; to: Theme.style("minimise") === "dock" ? 1 : 0; duration: Theme.time("minimise", 300); easing { type: Easing.BezierSpline; bezierCurve: [0.45, 0, 0.35, 1, 1, 1] } }
            NumberAnimation { target: win; property: "open"; to: Theme.style("minimise") === "dock" ? 1 : 0; duration: Theme.time("minimise", 160) }
        }
        PauseAnimation { duration: 500 }
        PropertyAction { target: win; properties: "at,down"; value: 0 }
        NumberAnimation { target: win; property: "open"; from: 0; to: 1; duration: Theme.time("windows", 280); easing.type: Easing.OutQuint }
    }
    Component.onCompleted: play()
}
