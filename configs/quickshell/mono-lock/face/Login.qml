import QtQuick
import QtQuick.Effects
import Quickshell
import qs.components

// Picture, name and password. It only draws: the keyboard is read in shell.qml.
Column {
    id: root
    required property var face
    required property var auth
    property color ink
    property real side: 0
    property bool plate: true // the field has glass of its own
    readonly property string who: Look.c.login.name || Look.ready.user || Quickshell.env("USER") || ""
    spacing: 14
    width: 320

    Item {
        width: 84; height: 84
        x: root.side < 0 ? 0 : (root.width - width) / 2
        Frost { face: root.face; anchors.fill: parent; radius: 100; corner: 42; visible: photo.status !== Image.Ready }
        Text { anchors.centerIn: parent; visible: photo.status !== Image.Ready; text: root.who.slice(0, 1).toUpperCase(); color: root.ink; font { family: "Inter Display"; pixelSize: 36; weight: Font.DemiBold } }
        Image { id: photo; anchors.fill: parent; asynchronous: true; visible: false; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(168, 168); source: Look.url(Look.c.login.avatar || Look.ready.face || "") }
        Rectangle { id: round; anchors.fill: parent; radius: 42; visible: false; layer.enabled: true }
        MultiEffect { anchors.fill: parent; source: photo; visible: photo.status === Image.Ready; maskEnabled: true; maskSource: round; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        Rectangle { anchors.fill: parent; radius: 42; color: "transparent"; border { width: 1; color: Qt.alpha(root.ink, 0.3) } }
    }
    Label { width: parent.width; text: root.who; color: root.ink; horizontalAlignment: root.side < 0 ? Text.AlignLeft : Text.AlignHCenter; font { family: "Inter Display"; pixelSize: 20; weight: Font.DemiBold } }

    Item {
        id: field
        width: 320; height: 48
        property real shake: 0
        transform: Translate { x: field.shake }
        SequentialAnimation {
            id: no
            loops: 2
            NumberAnimation { target: field; property: "shake"; to: 9; duration: 45 }
            NumberAnimation { target: field; property: "shake"; to: -9; duration: 80 }
            NumberAnimation { target: field; property: "shake"; to: 0; duration: 45 }
        }
        Connections { target: root.auth; ignoreUnknownSignals: true; function onRefused() { if (Look.moves) no.restart(); } }
        Frost { face: root.face; anchors.fill: parent; radius: 24 }
        Rectangle { // focus: a soft line that brightens while typing
            anchors.fill: parent; radius: Math.min(24, 24 * Theme.knob("lock", "radius") / 24); color: "transparent"
            border { width: 1.5; color: root.auth.state === "wrong" ? root.face.red : root.auth.state === "ok" ? root.face.accent : Qt.alpha(root.face.accent, root.auth.typed ? 0.75 : root.auth.awake ? 0.35 : 0) }
            Behavior on border.color { ColorAnimation { duration: 220 } }
        }
        Icon { x: 16; height: parent.height; size: 18; fill: 1; color: root.ink; opacity: 0.8; name: root.auth.state === "ok" ? "lock_open" : "lock" }
        Label { x: 46; height: parent.height; visible: !root.auth.typed; color: root.ink; opacity: 0.72; text: root.auth.state === "checking" ? "Checking…" : root.auth.state === "ok" ? "Welcome back" : root.auth.asked ? "Your answer" : "Password" }
        Item {
            x: 46; width: parent.width - 46 - 88; height: parent.height; clip: true
            Label { visible: root.auth.shown; anchors.right: implicitWidth > parent.width ? parent.right : undefined; height: parent.height; text: root.auth.shown ? root.auth.typed : ""; textFormat: Text.PlainText; elide: Text.ElideNone; color: root.ink; font.pixelSize: 15 }
            Row {
                id: dots
                visible: !root.auth.shown; spacing: 6; anchors.verticalCenter: parent.verticalCenter
                x: Math.min(0, parent.width - width)
                Repeater {
                    model: root.auth.typed.length
                    Rectangle { width: 8; height: 8; radius: 4; color: root.ink; scale: 0.2; opacity: 0; Component.onCompleted: { scale = 1; opacity = 1; } Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } } Behavior on opacity { NumberAnimation { duration: 90 } } }
                }
            }
        }
        component Round: Rectangle {
            id: knob
            property string icon
            signal used()
            width: 34; height: 34; radius: 17; anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(root.ink, spot.containsMouse ? 0.16 : 0)
            Icon { anchors.centerIn: parent; name: knob.icon; size: 18; fill: 1; color: root.ink }
            MouseArea { id: spot; anchors.fill: parent; hoverEnabled: true; onClicked: knob.used() }
        }
        Round { x: parent.width - 80; visible: root.auth.typed !== ""; icon: root.auth.shown ? "visibility_off" : "visibility"; onUsed: { root.auth.shown = !root.auth.shown; root.auth.wake(); } }
        Round { x: parent.width - 42; visible: root.auth.state !== "checking"; icon: root.auth.state === "ok" ? "check" : "arrow_forward"; onUsed: root.auth.submit() }
        Icon { x: parent.width - 38; anchors.verticalCenter: parent.verticalCenter; visible: root.auth.state === "checking"; name: "progress_activity"; size: 20; color: root.ink; RotationAnimation on rotation { running: root.auth.state === "checking"; from: 0; to: 360; duration: 900; loops: Animation.Infinite } }
    }
    Label {
        width: parent.width; height: 32; verticalAlignment: Text.AlignTop; wrapMode: Text.Wrap; maximumLineCount: 2; textFormat: Text.PlainText
        horizontalAlignment: root.side < 0 ? Text.AlignLeft : Text.AlignHCenter; font.pixelSize: 12
        text: root.auth.message || (root.auth.caps ? "Caps Lock is on" : "")
        color: root.auth.state === "wrong" ? root.face.red : root.ink
    }
}
