import QtQuick
import qs.services

// Volume, microphone or brightness. Large: something to drag, and where the sound goes.
Item {
    id: root
    property var d: null
    property bool shown: true
    property bool large: false
    readonly property string kind: d?.kind ?? "volume"
    readonly property bool off: kind === "volume" ? Audio.muted : kind === "mic" ? Audio.micMuted : false
    readonly property real value: kind === "volume" ? Audio.volume : kind === "mic" ? Audio.micVolume : Brightness.value
    readonly property string icon: kind === "volume" ? Audio.line : kind === "mic" ? (off ? "mic-off" : "mic") : "light_mode"
    readonly property string where: ((kind === "volume" ? Audio.sink : Audio.source)?.description ?? "")
    function put(v: real): void { if (kind === "volume") { if (Audio.muted && v > 0) Audio.toggleMute(); Audio.setVolume(v); } else if (kind === "mic") Audio.setMicVolume(v); else Brightness.set(v); }
    function flip(): void { if (kind === "volume") Audio.toggleMute(); else if (kind === "mic") Audio.toggleMic(); }
    implicitWidth: large ? 340 : kind === "mic" ? Math.round(42 + said.implicitWidth + 18) : 236; implicitHeight: large ? 104 : 36
    // small
    Glyph { visible: !root.large; x: 14; anchors.verticalCenter: parent.verticalCenter; size: 17; name: root.icon; color: root.off ? Tint.red : Tint.w(0.95) }
    Words { id: said; visible: !root.large && root.kind === "mic"; x: 42; height: parent.height; text: root.off ? "Microphone off" : "Microphone on"; font.pixelSize: 12 }
    Track { visible: !root.large && root.kind !== "mic"; live: false; ink: Tint.ice; thin: 4; x: 42; width: 138; value: root.value; dim: root.off; anchors.verticalCenter: parent.verticalCenter }
    Words { visible: !root.large && root.kind !== "mic"; anchors { right: parent.right; rightMargin: 15 } height: parent.height; font.pixelSize: 12; color: Tint.w(0.7); text: root.off ? "Off" : Math.round(root.value * 100) }
    // large
    Words { visible: root.large; x: 22; y: 15; width: 230; text: root.kind === "volume" ? "Volume" : root.kind === "mic" ? "Microphone" : "Brightness" }
    Words { visible: root.large && text !== ""; x: 22; y: 33; width: 240; text: root.kind === "brightness" ? "Built-in display" : root.where; color: Tint.w(0.55); font { pixelSize: 11; weight: Font.Medium } }
    Words { visible: root.large; y: 18; anchors { right: parent.right; rightMargin: 22 } text: root.off ? "Off" : Math.round(root.value * 100) + " %"; font.pixelSize: 20; font.weight: Font.Medium }
    Key { visible: root.large; x: 12; y: 54; icon: root.icon; enabled: root.kind !== "brightness"; opacity: 1; ink: root.off ? Tint.red : Tint.w(0.95); onClicked: root.flip() }
    Track { visible: root.large; ink: Tint.ice; x: 58; y: 65; width: root.width - 58 - 24; value: root.value; dim: root.off; onMoved: v => root.put(v) }
}
