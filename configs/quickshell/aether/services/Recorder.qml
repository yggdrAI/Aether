pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording. Aether Capture does the work when it is installed: its service leaves its state in a file, which is
// watched here, so nothing runs or stays connected while nothing is recorded. Without it the older way is used: the desktop
// portal, where you pick a screen, a window or an area, and ~/.local/share/aether-control/record.py.
Singleton {
    id: root
    readonly property bool capture: now !== null
    property var now: null // what Capture says
    property string old: "" // the older way: "", asking, on, saving
    readonly property string state: capture && old === "" ? ({ recording: "on", paused: "on", saving: "saving", asking: "asking", starting: "asking", counting: "asking" })[now.phase] ?? "" : old
    readonly property bool paused: capture && now.phase === "paused"
    readonly property var replay: capture ? now.replay ?? null : null
    readonly property string sound: capture && now.sound ? now.sound[0] ? now.sound[1] ? "both" : "system" : now.sound[1] ? "mic" : "none" : Settings.recordAudio
    FileView { path: Quickshell.env("XDG_RUNTIME_DIR") + "/aether-capture/state.json"; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoadFailed: root.now = null
        onLoaded: { let m; try { m = JSON.parse(text()); } catch (e) { return; } root.now = m; if (m.phase === "recording" || m.phase === "paused") { root.since = (m.at - (m.elapsed ?? 0)) * 1000; root.seconds = Math.floor(m.elapsed ?? 0); } else root.seconds = 0; } }
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/aether-capture"
    function send(o: var): void { Quickshell.execDetached([...Panels.cleanEnv, bin, "json", JSON.stringify(o)]); }
    function open(page: string): void { Panels.app([bin, "open", page]); }
    function pause(): void { if (capture) send({ do: "pause" }); }
    function saveReplay(): void { if (replay) Quickshell.execDetached([...Panels.cleanEnv, bin, "replay", "save"]); }
    function setSound(v: string): void { Settings.recordAudio = v; Settings.save(); if (capture) { two.command = ["sh", "-c", '"$0" set system "$1" && "$0" set mic "$2"', bin, String(v === "system" || v === "both"), String(v === "mic" || v === "both")]; two.running = true; } }
    Process { id: two }
    property string note: ""
    property string file: ""
    property real since: 0
    property int seconds: 0
    readonly property bool busy: state !== ""
    readonly property string time: Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0")
    readonly property string audio: Settings.recordAudio
    function toggle(): void { if (state === "on") stop(); else if (!busy) start(); }
    function start(): void { if (capture) record("full"); else portal(); }
    function portal(): void { note = ""; file = ""; old = "asking"; run.running = true; }
    function record(target: string): void { able.target = target; able.running = true; }
    // Capture needs one of these; until one is installed the older way goes on working
    Process { id: able; property string target: ""; command: ["sh", "-c", "command -v gpu-screen-recorder || command -v wf-recorder"]; onExited: c => { if (c === 0) root.send({ do: "record", target }); else root.portal(); } }
    function stop(): void { if (capture && old === "") { send({ do: "stop" }); return; } if (run.running) { if (old === "on") old = "saving"; run.signal(2); } }
    Timer { running: root.state === "on" && !root.paused; interval: 500; repeat: true; triggeredOnStart: true; onTriggered: root.seconds = Math.floor((Date.now() - root.since) / 1000) }
    Process {
        id: run
        command: [...Panels.cleanEnv, "python3", "-I", (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/aether-control/record.py", root.audio]
        stdout: SplitParser {
            onRead: line => {
                let m; try { m = JSON.parse(line); } catch (e) { return; }
                if (m.state === "on") { root.since = Date.now(); root.seconds = 0; root.old = "on"; }
                else if (m.state === "saved") { root.file = m.file; done.running = true; }
                else if (m.state === "error") { root.note = m.text; sad.command = ["notify-send", "-a", "Screen recording", "-i", "dialog-error", "Recording did not work", m.text]; sad.running = true; }
            }
        }
        onExited: { root.old = ""; root.seconds = 0; }
    }
    Process { id: sad }
    Process {
        id: done
        command: ["notify-send", "-a", "Screen recording", "-i", "video-x-generic", "-A", "play=Play", "-A", "folder=Show in folder", "Recording saved", root.file.split("/").pop()]
        stdout: StdioCollector { onStreamFinished: { const a = text.trim(); if (a === "play") Panels.app(["xdg-open", root.file]); else if (a === "folder") Panels.app(["dolphin", "--select", root.file]); } }
    }
}
