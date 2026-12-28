pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
Singleton {
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    function node(id: string, mic: bool): var { return id === "default_output" || id === "default_input" || id.startsWith("app:") ? (mic ? source : sink) : Pipewire.nodes.values.find(n => n.name === id.replace(/\.monitor$/, "")) ?? null; }
}
