import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.components
import qs.services

// Outputs or inputs to choose from
Column {
    id: root
    property string title
    property bool outputs: true
    readonly property var nodes: outputs ? Audio.outputs : Audio.inputs
    width: parent?.width ?? 0; spacing: 1; visible: nodes.length > 0
    Caption { text: root.title }
    Repeater {
        model: ScriptModel { values: root.nodes; objectProp: "id" }
        Pick {
            required property var modelData
            title: modelData.description || modelData.name
            on: modelData === (root.outputs ? Audio.sink : Audio.source); word: on ? "In use" : ""
            icon: ({ headphones: "headphones", tv: "monitor", mic: "mic" })[Audio.glyph(modelData)] ?? "speaker"
            onClicked: if (root.outputs) Pipewire.preferredDefaultAudioSink = modelData; else Pipewire.preferredDefaultAudioSource = modelData
        }
    }
}
