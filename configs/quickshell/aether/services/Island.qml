pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import qs.components

// What the pill at the top centre shows, and for how long. It only listens to what the shell already knows; the
// one thing it watches itself is the download folder. How it looks: island/Pill.qml.
// Order: what was opened, a level being changed, an event (urgent ones first), a notification, something that goes on, and last nothing.
Singleton {
    id: root
    readonly property bool on: Settings.island
    readonly property bool notes: on && Settings.islandNotes // else the cards in the corner do it (center/Toasts.qml)
    readonly property bool still: !Theme.motionOn || Theme.reduced || Settings.islandStill // nothing travels, it only fades
    readonly property real lively: still ? 0 : Settings.islandMotion
    readonly property real stay: Math.max(0.5, Settings.islandSeconds / 4) // everything that leaves by itself is measured with this
    property bool armed: false // values that arrive while starting are not news
    Timer { interval: 3000; running: true; onTriggered: { root.netWas = root.netNow(); root.btWas = root.btNow(); root.wasName = Audio.sink?.name ?? ""; root.sinks = root.names(); root.armed = true; } }

    // ---- opened by a click: what, and on which display
    property string opened: ""
    property var openedNote: null
    property var openedEvent: null
    property string screen: "" // where short messages appear: the display in use when they came
    property bool hovered: false
    function open(kind: string, where: string): void {
        letGo();
        openedNote = kind === "note" ? note : null; openedEvent = event; screen = where; opened = kind; level = "";
        if (event) { event = null; next(); }
    }
    function letGo(): void { if (Media.chosen && !Media.chosen.isPlaying && Media.running) Media.chosen = null; } // a resting player chosen by hand does not hide the one that plays
    function close(): void { letGo(); const n = openedNote; opened = ""; openedNote = null; openedEvent = null; if (n) Notifs.hideToast(n); }
    onOpenedNoteChanged: if (!openedNote && opened === "note") opened = ""
    Connections { target: Ui; function onPanelChanged() { if (Ui.panel !== "") root.close(); } }

    // ---- levels: they follow the hand, so they come at once and only the last one counts
    property string level: "" // volume, mic, brightness
    Timer { id: levelEnd; interval: 1400; running: root.level !== "" && !root.hovered; onTriggered: root.level = "" }
    function turn(kind: string): void {
        if (!on || !armed || Ui.controlOpen || opened === kind || Ui.panel === "flyout" && (Ui.flyout === "audio" || Ui.flyout === "mic")) return;
        if (level === "") screen = Ui.here().name;
        level = kind; levelEnd.restart(); weigh();
    }
    property bool fresh: false // another output or microphone has just become the usual one: its volume did not change
    Timer { id: settle; interval: 700; onTriggered: root.fresh = false }
    Connections {
        target: Audio
        function onSinkChanged() { root.fresh = true; settle.restart(); moved.restart(); }
        function onSourceChanged() { root.fresh = true; settle.restart(); }
        function onVolumeChanged() { if (!root.fresh) root.turn("volume"); }
        function onMutedChanged() { if (!root.fresh) root.turn("volume"); }
        function onMicMutedChanged() { if (!root.fresh) root.turn("mic"); }
    }
    Connections { target: Brightness; function onChangedByUser() { root.turn("brightness"); } }

    // ---- events: one after the other
    property var event: null // { kind, seconds, … }
    property var queue: []
    function tell(e: var, quietly: bool): void {
        if (!on || !armed || quietly && Settings.dnd) return;
        const song = e.kind === "song";
        e.rank = e.kind === "warning" || e.kind === "battery" && Power.low ? 2 : song ? 0 : 1; e.at = Date.now();
        if (song ? !Settings.islandMedia : !Settings.islandEvents && !(e.kind === "battery" && Power.critical)) return;
        weigh();
        const same = x => x.kind === e.kind && x.id === e.id || e.kind === "bluetooth" && x.kind === "output" && x.title === e.title; // a headset is told once
        const now = event && !same(event) ? event : null; let q = queue.filter(x => !same(x));
        if (now && now.rank >= e.rank && now.rank > 0) { if (!song) queue = order([...q, e]); return; } // waits; a song does not, it can be seen anyway
        if (now && now.rank > 0) q = [now, ...q]; // comes back afterwards
        queue = order(q);
        if (!event) screen = Ui.here().name;
        event = e; eventEnd.restart();
    }
    function order(q: var): var { return q.map((e, i) => [e, i]).sort((a, b) => b[0].rank - a[0].rank || a[1] - b[1]).map(x => x[0]).slice(0, 4); }
    function next(): void { const q = queue.filter(e => e.rank > 1 || Date.now() - e.at < 15000); queue = q.slice(1); event = q[0] ?? null; if (event) eventEnd.restart(); } // old news is none
    Timer { id: eventEnd; interval: (root.event?.seconds ?? 3) * 1000 * root.stay; running: root.event !== null && root.level === "" && root.opened === "" && !root.hovered; onTriggered: root.next() }

    // ---- notifications: the newest; an urgent one comes back until it is dealt with
    readonly property var note: notes ? Notifs.toasts[0] ?? null : null
    // What not everybody beside you has to read: codes and passwords, everything while the screen is being recorded, or always if set so
    function secret(n: var): bool { return n !== null && (!Settings.islandPreview || Recorder.state === "on" || /\b(otp|pass(word|code|phrase)|one[- ]time|verification|(security|login|access|auth\w*|confirmation) code|2fa)\b/i.test(n.summary + " " + n.body)); }
    readonly property int more: notes ? Notifs.toasts.filter(t => t !== note && !t.critical).length : 0
    property int noteWas: 0
    onNoteChanged: { if (note && note.key > noteWas) { noteWas = note.key; if (!event && level === "") screen = Ui.here().name; weigh(); } if (openedNote && !Notifs.toasts.includes(openedNote)) { openedNote = null; } }
    Timer {
        interval: (root.note?.seconds ?? 6) * 1000
        running: root.note !== null && root.note.seconds > 0 && root.level === "" && !root.event && root.opened === "" && !root.hovered
        onTriggered: { for (const t of Notifs.toasts.slice()) if (!t.critical) Notifs.hideToast(t); }
    }

    // ---- what goes on
    readonly property string activity: !on ? "" : Recorder.busy && Recorder.state !== "asking" ? "recording" : Object.keys(loading).length ? "loading" : Settings.islandMedia && song && !stale ? "media" : ""
    readonly property var player: opened !== "media" && !Media.player?.isPlaying && Media.running ? Media.running : Media.player
    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool song: (player?.trackTitle ?? "") !== ""
    property bool stale: true // paused for a while: out of sight
    onPlayingChanged: { if (playing) stale = false; if (playing && trackWas !== track) heard.restart(); }
    onStaleChanged: if (stale) trackWas = "" // after a longer rest its name is news again
    Timer { running: !root.playing && !root.stale; interval: 20000; onTriggered: root.stale = true }
    // Players announce a new song in pieces: title first, artist and cover a moment later
    readonly property string track: song ? `${player.trackTitle}|${player.trackArtist}` : ""
    property string trackWas: ""
    onTrackChanged: heard.restart()
    Timer { id: heard; interval: 450; onTriggered: { if (!root.playing || !root.track || root.track === root.trackWas) return; root.trackWas = root.track; root.tell({ kind: "song", seconds: 4 }, true); } }

    // ---- battery
    readonly property string cell: !Power.present ? "" : Power.plugged ? "in" : Power.critical ? "critical" : Power.low ? "low" : "out"
    property string cellWas: ""
    onCellChanged: power.restart()
    Timer {
        id: power; interval: 500 // a loose plug
        onTriggered: {
            const was = root.cellWas; root.cellWas = root.cell; if (!was || was === root.cell || !root.cell) return;
            if (was === "critical" && root.cell === "low") return;
            root.tell({ kind: "battery", seconds: root.cell === "critical" ? 12 : root.cell === "low" ? 7 : 3.5 }, false);
        }
    }
    readonly property bool full: Power.present && Power.dev?.state === UPowerDeviceState.FullyCharged
    onFullChanged: if (full) tell({ kind: "battery", seconds: 3.5 }, true)

    // ---- networks and Bluetooth. Both flicker while they connect, so only what has settled is told.
    function netNow(): string { return Net.wired ? "lan" : !Net.wifiOn ? "off" : Net.network ? "to " + Net.network.name : "none"; }
    property string netWas: ""
    readonly property string net: netNow()
    onNetChanged: linked.restart()
    Timer {
        id: linked; interval: 1300
        onTriggered: {
            const n = root.netNow(), was = root.netWas; root.netWas = n; if (n === was || !root.armed || Ui.panel === "flyout" && Ui.flyout === "wifi") return;
            const name = was.startsWith("to ") ? was.slice(3) : "";
            root.tell({ kind: "wifi", seconds: 3.2, title: n === "lan" ? "Ethernet" : n.startsWith("to ") ? n.slice(3) : n === "off" ? "Wi-Fi" : name || "Wi-Fi", sub: n === "off" ? "Off" : n === "none" ? "Not connected" : "Connected", bad: n === "none" }, true);
        }
    }
    function btNow(): var { const o = {}; for (const d of Net.btConnected) o[d.address] = { name: d.name || d.deviceName || "Bluetooth device", icon: d.icon ?? "" }; return o; }
    property var btWas: ({})
    readonly property string bt: Object.keys(btNow()).sort().join()
    property real btAt: 0
    onBtChanged: { btAt = Date.now(); paired.restart(); }
    Timer {
        id: paired; interval: 900
        onTriggered: {
            const now = root.btNow(), was = root.btWas; root.btWas = now; if (Ui.panel === "flyout" && Ui.flyout === "bluetooth") return;
            for (const a in now) if (!was[a]) root.tell({ kind: "bluetooth", id: a, seconds: 3.5, title: now[a].name, icon: now[a].icon, sub: "Connected" }, true);
            for (const a in was) if (!now[a]) root.tell({ kind: "bluetooth", id: a, seconds: 3, title: was[a].name, icon: was[a].icon, sub: "Disconnected", bad: true }, true);
        }
    }

    // ---- where the sound goes. Headphones have an output of their own here, also those with a cable, so PipeWire tells of all of them.
    property string wasName: ""
    property var sinks: ({}) // outputs that were there a moment ago: node name -> what it is called
    function called(n: var): string { return (n?.nickname && /^bluez/.test(n.name) ? n.nickname : n?.description || n?.nickname || n?.name || "").replace(/^Built-in Audio (Analog Stereo )?/, "") || "Built-in Audio"; }
    function names(): var { const o = {}; for (const n of Audio.outputs) o[n.name] = { title: called(n), icon: Audio.glyph(n) }; return o; }
    Timer {
        id: moved; interval: 1100
        onTriggered: {
            const now = Audio.sink, was = root.wasName, seen = root.sinks, name = now?.name ?? ""; root.wasName = name; root.sinks = root.names();
            if (!was || !name || was === name || !root.armed || Ui.panel === "flyout" && Ui.flyout === "audio") return;
            if ((/^bluez/.test(name) || /^bluez/.test(was)) && Date.now() - root.btAt < 8000) return; // Bluetooth has told already
            const gone = !root.sinks[was] && seen[was];
            root.tell(gone ? { kind: "output", seconds: 3, title: seen[was].title, icon: seen[was].icon, sub: "Disconnected", bad: true }
                : { kind: "output", seconds: 3.5, title: root.called(now), icon: Audio.glyph(now), sub: seen[name] ? "Sound output" : "Connected" }, true);
        }
    }

    // ---- downloads: browsers write to a file with an ending of its own and rename it when it is complete.
    // The kernel says so (gio monitor), nothing is looked up in between.
    property var loading: ({}) // unfinished file -> when it started
    property string folder: ""
    property bool found: false
    readonly property var half: /\.(crdownload|part|partial|download|opdownload|aria2|!qB)$/i
    Process { running: root.on; command: ["xdg-user-dir", "DOWNLOAD"]; stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p && p !== Quickshell.env("HOME")) { root.folder = p; root.found = true; } } } }
    Process {
        id: watch
        running: root.on && root.found // the command must be complete first
        command: ["gio", "monitor", "-d", root.folder]
        stdout: SplitParser { onRead: line => root.onDisk(line) }
        onRunningChanged: if (!running) root.loading = {}
    }
    function onDisk(line: string): void {
        const head = root.folder + ": "; if (!line.startsWith(head)) return; line = line.slice(head.length);
        let m;
        if ((m = line.match(/^(.*): renamed to (.*)$/)) !== null) { drop(m[1]); if (half.test(m[1]) && !half.test(m[2])) tell({ kind: "download", id: m[2], seconds: 5, file: m[2] }, true); else if (half.test(m[2])) add(m[2]); }
        else if ((m = line.match(/^(.*): (?:created|moved in)/)) !== null) { if (half.test(m[1])) add(m[1]); }
        else if ((m = line.match(/^(.*): (?:deleted|moved out)/)) !== null) drop(m[1]);
    }
    function add(f: string): void { loading = Object.assign({}, loading, { [f]: Date.now() }); }
    function drop(f: string): void { if (loading[f] === undefined) return; const l = Object.assign({}, loading); delete l[f]; loading = l; }

    // ---- while the processor has more to do than it can, nothing moves for decoration
    property bool busy: false
    function weigh(): void { if (!pressure.path) pressure.path = "/proc/pressure/cpu"; else pressure.reload(); }
    FileView { id: pressure; printErrors: false; onLoaded: root.busy = parseFloat(text().match(/some avg10=([\d.]+)/)?.[1] ?? "0") > 30 }
    Timer { interval: 5000; repeat: true; running: root.activity === "media" && root.playing; onTriggered: root.weigh() }

    // ---- for the command line: qs -c aether ipc call island …
    property string shape: "" // told by the pill
    IpcHandler {
        target: "island"
        function status(): string { return JSON.stringify({ on: root.on, notes: root.notes, opened: root.opened, level: root.level, event: root.event, waiting: root.queue.length, note: root.note?.summary ?? "", activity: root.activity, loading: Object.keys(root.loading).length, busy: root.busy, shape: root.shape }); }
        function enable(yes: bool): void { Settings.island = yes; Settings.save(); }
        function notifications(yes: bool): void { Settings.islandNotes = yes; Settings.save(); }
        function tell(kind: string): string { // the present state of something, as if it had just changed
            if (["volume", "mic", "brightness"].includes(kind)) root.turn(kind);
            else if (kind === "battery" || kind === "song") root.tell({ kind, seconds: 3.5 }, false);
            else if (kind === "wifi") { root.netWas = ""; linked.restart(); }
            else return "volume, mic, brightness, battery, song, wifi";
            return "";
        }
        function warn(title: string, text: string): void { root.tell({ kind: "warning", id: title, seconds: 8, title, sub: text }, false); } // for the other Aether programs
        function set(key: string, value: string): string { // the settings page: ~/.config/quickshell/aether-wall/ui/IslandPage.qml
            const k = key === "toastSeconds" || key === "island" ? key : "island" + key.charAt(0).toUpperCase() + key.slice(1), old = Settings[k], span = ({ islandSeconds: [2, 10], islandMotion: [0, 1.5], islandOffset: [0, 24], toastSeconds: [2, 20] })[k];
            let v;
            if (typeof old === "boolean") { if (value !== "true" && value !== "false") return "true or false"; v = value === "true"; }
            else if (span) { v = Number(value); if (value.trim() === "" || !isFinite(v)) return "a number"; v = Math.max(span[0], Math.min(span[1], v)); }
            else if (k === "islandDisplays") { if (value !== "all" && value !== "active") return "all or active"; v = value; }
            else return "island, notes, media, events, preview, quiet, seconds, motion, still, offset, displays, toastSeconds";
            Settings[k] = v; Settings.save(); return "";
        }
        function toggle(): void { if (root.opened) root.close(); else root.open(root.song && Settings.islandMedia ? "media" : "glance", Ui.here().name); }
        function close(): void { root.close(); }
    }
}
