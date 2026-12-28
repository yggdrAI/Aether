import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.components
import qs.services
import qs.popup

// Sound menu: master volume, every app that is playing, the microphone, and what is used for output and input.
// Everything comes from PipeWire as it happens, and only while this is open; nothing is asked for on a timer.
Column {
    id: root
    spacing: 10
    function speaker(v: real, muted: bool): string { return muted ? "volume-x" : v < 0.005 ? "volume" : v < 0.5 ? "volume-1" : "volume-2"; }

    // ---- who is playing. An app can have several streams, browsers for one: they share a row.
    readonly property var streams: Audio.playing.filter(n => !n.properties?.["node.link-group"]) // not equalizers and the like
    readonly property var routes: Pipewire.linkGroups.values.filter(g => g.source && streams.includes(g.source))
    PwObjectTracker { objects: [...Audio.playing, ...root.routes] }
    // Some apps, Brave for one, are listed under another name than their program: go by what the entry starts
    function iconOf(bin: string): string { return !bin ? "" : DesktopEntries.applications.values.find(e => e.command[0]?.split("/").pop() === bin)?.icon ?? ""; }
    readonly property var apps: { // name -> { icon, nodes, live }
        const out = {};
        for (const n of streams) {
            const about = Audio.app(n), bin = n.properties?.["application.process.binary"], icon = about.icon !== "audio-x-generic" && Quickshell.iconPath(about.icon, true) ? about.icon : iconOf(bin) || "audio-x-generic", name = about.name.replace(/ \(Launcher\)$/, ""), a = out[name] ?? (out[name] = { icon, nodes: [], live: false });
            a.nodes.push(n);
            if (routes.some(g => g.source === n && g.state === PwLinkState.Active)) a.live = true;
        }
        return out;
    }
    readonly property var live: Object.keys(apps).filter(k => apps[k].live).sort((a, b) => a.localeCompare(b))
    property var kept: [] // one that has just been paused stays for a moment, so it can be started again or turned down
    readonly property var shown: kept.filter(k => apps[k])
    onLiveChanged: { kept = [...new Set([...kept, ...live])].sort((a, b) => a.localeCompare(b)); linger.restart(); }
    Timer { id: linger; interval: 5000; onTriggered: root.kept = root.live }
    property bool settled: false // the first answers from PipeWire take a moment
    Timer { interval: 250; running: true; onTriggered: root.settled = true }

    // ---- master
    Dial { title: "Master volume"; icon: Audio.line; words: !Audio.sink ? "No output" : Audio.muted ? "Muted" : ""; enabled: Audio.sink !== null; tint: Tone.on; value: Audio.volume; dim: Audio.muted; onMoved: v => Audio.setVolume(v); onPressed: Audio.toggleMute() }
    Rule {}

    // ---- apps
    Label { visible: root.shown.length === 0; opacity: root.settled ? 1 : 0; x: 4; height: 26; text: "Nothing is playing"; font.pixelSize: 12; color: Theme.textFaint }
    Flickable {
        id: list
        visible: root.shown.length > 0
        width: parent.width; height: Math.min(rows.implicitHeight, 5 * 46); contentHeight: rows.implicitHeight
        clip: true; interactive: contentHeight > height; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: rows
            width: parent.width
            Repeater {
                model: ScriptModel { values: root.shown }
                Item {
                    id: row
                    required property string modelData
                    property var about: ({ icon: "", nodes: [], live: false })
                    readonly property var now: root.apps[modelData]
                    onNowChanged: if (now) about = now
                    readonly property var parts: about.nodes.filter(n => n?.audio).map(n => n.audio)
                    readonly property real level: parts.length ? Math.max(...parts.map(a => a.volume)) : 0
                    readonly property bool muted: parts.length > 0 && parts.every(a => a.muted)
                    width: rows.width; height: 46
                    opacity: 0
                    Component.onCompleted: { if (now) about = now; opacity = Qt.binding(() => row.about.live ? 1 : 0.55); }
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    AppIcon { x: 2; anchors.verticalCenter: parent.verticalCenter; implicitSize: 24; icon: row.about.icon }
                    Label { x: 36; y: 4; width: parent.width - 112; height: 16; text: row.modelData; textFormat: Text.PlainText; font.pixelSize: 12 }
                    Percent { x: parent.width - 34 - width; y: 4; width: 50; text: row.muted ? "Muted" : Math.round(row.level * 100) + "%" }
                    Fader { x: 36; y: 22; width: parent.width - 36 - 34; label: row.modelData; value: row.level; dim: row.muted; onMoved: v => { for (const a of row.parts) a.volume = v; } }
                    Tap { anchors { right: parent.right; verticalCenter: parent.verticalCenter } label: "Mute " + row.modelData; icon: root.speaker(row.level, row.muted); tint: row.muted ? Theme.textFaint : Theme.textMuted; onClicked: { const to = !row.muted; for (const a of row.parts) a.muted = to; } }
                }
            }
        }
    }
    Rule {}

    Dial { visible: Audio.source !== null; title: "Microphone"; icon: Audio.micMuted ? "mic-off" : "mic"; words: Audio.micMuted ? "Muted" : ""; value: Audio.micVolume; dim: Audio.micMuted; onMoved: v => Audio.setMicVolume(v); onPressed: Audio.toggleMic() }
    Rule {}
    Devices { title: "Output" }
    Devices { title: "Input"; outputs: false }
}
