import QtQuick
import qs.components

// One dock slot. The dock decides where it is and how large; it only draws.
Item {
    id: root
    property real size: 36
    property string icon
    property bool separator: false
    property color ink: Theme.wallInk // dots and separators
    property var minis: null    // a folder without its own icon shows its first apps
    property bool held: false   // being dragged
    property int windows: 0
    property bool focused: false
    property bool hovered: false
    property bool pressed: false
    property bool recording: false // Obsidian Capture is at work
    property real lift: 0
    property real born: 0
    // Started from here: one small hop, then the dot underneath breathes until its window is there
    property bool starting: false
    function launch(): void { if (Theme.style("dock") !== "none") { hop.restart(); starting = true; late.restart(); } }
    onWindowsChanged: starting = false
    Timer { id: late; interval: 6000; onTriggered: root.starting = false }
    Component.onCompleted: born = 1
    Behavior on born { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

    Item {
        id: art
        width: 64; height: 64
        x: (root.width - 64) / 2
        y: root.height - 14 - 64 - root.lift
        transformOrigin: Item.Bottom
        scale: root.size / 64 * root.born * press
        property real press: root.pressed ? 0.9 : 1
        Behavior on press { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        visible: !root.separator
        opacity: root.held ? 0.75 : root.hovered || root.focused ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }

        Loader {
            anchors.fill: parent
            sourceComponent: root.minis ? folder : glyph
        }
        Component {
            id: folder
            Rectangle {
                radius: 15; color: Qt.alpha(Theme.glass, 0.72); border { width: 1; color: Theme.borderBright }
                Grid { anchors.centerIn: parent; columns: 2; spacing: 4; Repeater { model: (root.minis ?? []).slice(0, 4); DockGlyph { required property var modelData; width: 23; height: 23; icon: modelData.icon } } }
            }
        }
        Component { id: glyph; DockGlyph { icon: root.icon } }
        Rectangle { visible: root.recording; x: 49; y: 3; width: 14; height: 14; radius: 7; color: Theme.red; border { width: 2; color: "#101215" } }
    }
    Rectangle { visible: root.separator; width: 2; height: 26; radius: 1; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 19 } color: root.ink; opacity: root.hovered ? 0.8 : 0.4 }
    Row { // a dot per window, up to three; the focused app gets a short bar
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
        spacing: 0
        Repeater { // all three are always there, so that they can grow, shrink and melt into one
            model: 3
            Item {
                id: dot
                required property int index
                readonly property bool on: index === 0 ? root.windows > 0 || root.starting : !root.focused && index < root.windows
                width: !on ? 0 : root.focused ? 15 : 6; height: 3
                Behavior on width { NumberAnimation { duration: Theme.time("dock", 240); easing.type: Easing.OutQuint } }
                Rectangle {
                    x: 1.5; width: Math.max(0, parent.width - 3); height: 3; radius: 1.5
                    color: root.focused && Theme.accent.hslSaturation > 0.1 ? Theme.accent : root.ink
                    opacity: !dot.on ? 0 : root.focused ? 1 : root.starting && root.windows === 0 ? 0.35 + 0.5 * breath.value : 0.8
                    Behavior on opacity { enabled: !root.starting; NumberAnimation { duration: Theme.time("dock", 160) } }
                    Behavior on color { ColorAnimation { duration: Theme.normal } }
                }
            }
        }
    }
    SequentialAnimation {
        id: hop
        NumberAnimation { target: root; property: "lift"; to: 13 * Math.min(1.2, Theme.travel); duration: Theme.ms(190); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "lift"; to: 0; duration: Theme.ms(300); easing.type: Easing.InOutQuad }
    }
    QtObject { id: breath; property real value: 0 }
    SequentialAnimation {
        running: root.starting && root.windows === 0 && Theme.motionOn; loops: 8 // ends by itself
        NumberAnimation { target: breath; property: "value"; to: 1; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { target: breath; property: "value"; to: 0; duration: 420; easing.type: Easing.InOutSine }
    }
}
