import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services

// Volume, microphone and brightness feedback, just above the bottom edge
PanelWindow {
    id: root
    property string icon
    property real value: 0
    property bool dimmed: false
    readonly property color tint: icon.startsWith("bright") || icon.startsWith("mic") ? Theme.accent : Theme.accent
    property bool shown: false
    property bool armed: false // ignore values that arrive while starting up
    Timer { interval: 3000; running: true; onTriggered: root.armed = true }
    function flash(i: string, v: real, d: bool): void {
        if (!armed || Ui.controlOpen) return;
        icon = i; value = v; dimmed = d; shown = true; hide.restart();
    }
    Timer { id: hide; interval: 1400; onTriggered: root.shown = false }
    Connections {
        target: Audio
        function onVolumeChanged() { root.flash(Audio.icon, Audio.volume, Audio.muted); }
        function onMutedChanged() { root.flash(Audio.icon, Audio.volume, Audio.muted); }
        function onMicMutedChanged() { root.flash(Audio.micMuted ? "mic_off" : "mic", Audio.micVolume, Audio.micMuted); }
    }
    Connections { target: Brightness; function onChangedByUser() { root.flash("brightness_6", Brightness.value, false); } }

    visible: shown || pill.opacity > 0.01
    anchors.bottom: true
    margins.bottom: 100
    implicitWidth: 280; implicitHeight: 70
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.namespace: "aether-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    Glass {
        part: "osd"
        id: pill
        width: 260; height: 48; x: 10; y: root.shown ? 8 : 8 + Theme.away("notices", 12)
        scale: root.shown ? 1 : 1 - Theme.away("notices", 0.05)
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
        radius: 24; depth: 0.4
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
        Icon { x: 16; height: parent.height; name: root.icon; size: 20; fill: 1; color: root.dimmed ? Theme.red : root.tint }
        Rectangle {
            x: 48; width: 156; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: Theme.surfaceHover
            Rectangle { height: 6; radius: 3; width: parent.width * Math.min(1, root.value); color: root.dimmed ? Theme.textFaint : root.tint; Behavior on width { NumberAnimation { duration: Theme.ms(70); easing.type: Easing.OutQuad } } }
        }
        Label { anchors { right: parent.right; rightMargin: 16 } height: parent.height; text: root.dimmed ? "Off" : Math.round(root.value * 100); font.pixelSize: 12 }
    }
}
