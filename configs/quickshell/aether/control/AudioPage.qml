import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import qs.components
import qs.services

Column {
    id: root
    property bool active: false
    spacing: 4
    PwObjectTracker { objects: [...Audio.outputs, ...Audio.inputs, ...Audio.playing, ...Audio.listening] }
    // Paired headphones and speakers that are not connected now
    readonly property var away: Net.btOn ? Bluetooth.devices.values.filter(d => d.paired && !d.connected && /head|audio/.test(d.icon)) : []

    Heading { text: "Output" }
    Slider { width: parent.width; visible: Audio.sink !== null; icon: Audio.icon; value: Audio.volume; dimmed: Audio.muted; onMoved: v => Audio.setVolume(v); onIconClicked: Audio.toggleMute() }
    Item { width: parent.width; height: 11; Level { x: 4; y: 3; width: parent.width - 8; node: Audio.sink; active: root.active } }
    Label { visible: !Audio.outputs.length; text: "No speakers or headphones found"; height: 34; leftPadding: 4; font.pixelSize: 12; color: Theme.textFaint }
    Repeater {
        model: ScriptModel { values: Audio.outputs; objectProp: "id" }
        Line { required property var modelData; icon: Audio.glyph(modelData); title: modelData.description || modelData.name; on: modelData === Audio.sink; word: on ? "In use" : ""; onClicked: Pipewire.preferredDefaultAudioSink = modelData }
    }
    Repeater {
        model: ScriptModel { values: root.away; objectProp: "address" }
        Line { required property var modelData; icon: "headphones"; title: modelData.name; detail: "Bluetooth"; word: modelData.state === BluetoothDeviceState.Connecting ? "Connecting…" : "Connect"; onClicked: modelData.connect() }
    }
    Heading { text: "Microphone" }
    Slider { width: parent.width; visible: Audio.source !== null; icon: Audio.micMuted ? "mic_off" : "mic"; value: Audio.micVolume; dimmed: Audio.micMuted; onMoved: v => Audio.setMicVolume(v); onIconClicked: Audio.toggleMic() }
    Item { width: parent.width; height: 11; visible: Audio.source !== null; Level { x: 4; y: 3; width: parent.width - 8; node: Audio.source; active: root.active } }
    Label { visible: !Audio.inputs.length; text: "No microphone found"; height: 34; leftPadding: 4; font.pixelSize: 12; color: Theme.textFaint }
    Repeater {
        model: ScriptModel { values: Audio.inputs; objectProp: "id" }
        Line { required property var modelData; icon: "mic"; title: modelData.description || modelData.name; on: modelData === Audio.source; word: on ? "In use" : ""; onClicked: Pipewire.preferredDefaultAudioSource = modelData }
    }
    Label { visible: Audio.listening.length > 0; width: parent.width; leftPadding: 4; height: 24; font.pixelSize: 11; color: Theme.textMuted; text: "Listening now: " + [...new Set(Audio.listening.map(n => Audio.app(n).name))].join(", ") }
    Heading { text: "Apps" }
    Label { visible: !Audio.playing.length; text: "Nothing is playing"; height: 34; leftPadding: 4; font.pixelSize: 12; color: Theme.textFaint }
    Repeater {
        model: ScriptModel { values: Audio.playing; objectProp: "id" }
        Item {
            id: one
            required property var modelData
            readonly property var about: Audio.app(modelData)
            width: root.width; height: 68
            AppIcon { x: 4; y: 20; implicitSize: 30; icon: one.about.icon }
            Label { x: 46; width: parent.width - 50; height: 20; font.pixelSize: 12; textFormat: Text.PlainText; text: one.about.name + (one.about.media && one.about.media !== one.about.name ? "  ·  " + one.about.media : "") }
            Slider {
                x: 44; y: 22; width: parent.width - 44; icon: "volume_up"; value: one.modelData.audio?.volume ?? 0; dimmed: one.modelData.audio?.muted ?? false
                onMoved: v => { if (one.modelData.audio) one.modelData.audio.volume = v; }
                onIconClicked: if (one.modelData.audio) one.modelData.audio.muted = !one.modelData.audio.muted
            }
            Level { x: 48; y: 60; height: 3; width: parent.width - 52; node: one.modelData; active: root.active }
        }
    }
}
