import QtQuick
import qs.components
import qs.services
import qs.popup

Column {
    spacing: 10
    Dial {
        enabled: Audio.source !== null; title: "Microphone"; icon: Audio.micMuted ? "mic-off" : "mic"; tint: Tone.on
        words: !Audio.source ? "Not found" : Audio.micMuted ? "Muted" : ""; value: Audio.micVolume; dim: Audio.micMuted
        onMoved: v => Audio.setMicVolume(v); onPressed: Audio.toggleMic()
    }
    Rule {}
    Fact { name: "In use by"; value: Audio.micUsers.join(", ") || "No app" }
    Rule { visible: Audio.inputs.length > 0 }
    Devices { title: "Input"; outputs: false }
}
