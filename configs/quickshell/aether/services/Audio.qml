pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

Singleton {
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? true
    readonly property string icon: muted || volume < 0.005 ? "volume_off" : volume < 0.34 ? "volume_mute" : volume < 0.67 ? "volume_down" : "volume_up"

    readonly property var outputs: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var inputs: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream)
    // Programs making sound, and programs listening (not our own level meter)
    readonly property var playing: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream)
    readonly property var listening: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioInStream && !/quickshell/i.test(n.name + (n.properties?.["application.name"] ?? "")))
    // Who is really recording from the microphone now: a running connection, not just an app that could
    readonly property var micRoutes: Pipewire.linkGroups.values.filter(g => g.source && !g.source.isSink && !g.source.isStream && listening.includes(g.target))
    readonly property var micUsers: [...new Set(micRoutes.filter(g => g.state === PwLinkState.Active).map(g => app(g.target).name))]
    PwObjectTracker { objects: [...micRoutes, ...micRoutes.map(g => g.target)] }
    readonly property string line: muted || volume < 0.005 ? "volume-x" : volume < 0.34 ? "volume" : volume < 0.67 ? "volume-1" : "volume-2"
    function app(n: var): var { const p = n.properties ?? {}, e = DesktopEntries.heuristicLookup(p["application.process.binary"] || p["application.name"] || n.name) ?? DesktopEntries.heuristicLookup(p["application.name"] || n.name); return { name: e?.name ?? (p["application.name"] || n.description || n.name), icon: e?.icon || p["application.icon-name"] || "audio-x-generic", media: p["media.name"] ?? "" }; }
    function glyph(n: var): string { const s = (n?.name ?? "") + (n?.description ?? ""); return /head|bluez|stinger|buds/i.test(s) ? "headphones" : /hdmi|displayport/i.test(s) ? "tv" : n?.isSink ? "speaker" : "mic"; }

    function setVolume(v: real): void { if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(1, v)); }
    function setMicVolume(v: real): void { if (source?.audio) source.audio.volume = Math.max(0, Math.min(1, v)); }
    function toggleMute(): void { if (sink?.audio) sink.audio.muted = !sink.audio.muted; }
    function toggleMic(): void { if (source?.audio) source.audio.muted = !source.audio.muted; }

    // Touchpad volume, sent by aether-gestures.lua. The running value is kept here
    // because PipeWire reports changes back slightly late.
    property real swipe: 0
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "custom" || !e.data.startsWith("aether-volume ")) return;
            const v = e.data.slice(12);
            if (v === "start") { swipe = volume; return; }
            const d = Number(v);
            swipe = Math.max(0, Math.min(1, swipe + d));
            if (d > 0 && muted) sink.audio.muted = false;
            setVolume(swipe);
        }
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
}
