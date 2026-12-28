pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Everything the service says, and every question to it. Nothing here is guessed: buttons send, the service answers.
Singleton {
    id: root
    property bool on: false
    property var st: null
    readonly property var none: ({})
    readonly property var own: st?.own ?? none
    readonly property var sp: st?.spotify ?? none
    readonly property var account: st?.account ?? none
    readonly property var conf: st?.conf ?? none
    readonly property bool spot: st?.active === "spotify"
    readonly property var cur: spot ? sp : own
    readonly property var track: cur.track ?? null
    readonly property bool playing: cur.playing ?? false
    readonly property real len: track?.duration ?? 0
    readonly property bool canSeek: track !== null && (!spot || (sp.canSeek ?? false))
    property var info: none     // bands, presets
    property var count: none
    property var scan: none
    property int rev: 0         // the library changed
    property string note: ""
    property var b: []          // spectrum, outline, loudness
    property var w: []
    property var l: [0, 0]
    property string cover: ""   // file of the cover being shown, "" if there is none
    signal bye()

    property int n: 0
    property var waiting: ({})
    function ask(what: string, args: var, back: var): void { n++; if (back) waiting[n] = back; sock.write(JSON.stringify({ id: back ? n : null, do: what, args: args ?? {} }) + "\n"); sock.flush(); }
    function ctl(what: string, value: var): void { ask("control", { what, value: value ?? null, who: spot ? "spotify" : "own" }); }
    function set(k: string, v: var): void { if (st) st = Object.assign({}, st, { conf: Object.assign({}, conf, { [k]: v }) }); ask("set", { key: k, value: v }); }
    function say(t: string): void { note = t; quiet.restart(); }
    function url(path: var): string { return path ? path.startsWith("https://") ? path : "file://" + path.split("/").map(encodeURIComponent).join("/") : ""; }
    function small(path: var): string { return url(path?.startsWith("/") ? path.replace(/\.jpg$/, "-s.jpg") : path); }
    function time(s: real): string { s = Math.max(0, Math.floor(s || 0)); const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60; return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s % 60).padStart(2, "0"); }
    function long(s: real): string { const m = Math.round((s || 0) / 60); return m >= 60 ? Math.floor(m / 60) + " h " + m % 60 + " min" : m + " min"; }
    function many(n: int, one: string): string { return n + " " + one + (n === 1 ? "" : "s"); }
    function grade(t: var): string { if (!t?.codec) return ""; const lossless = /flac|alac|pcm|ape|wavpack|tta/.test(t.codec); return [t.codec.startsWith("pcm") ? "WAV" : t.codec.toUpperCase(), lossless && t.bits ? t.bits + "-bit" : t.bitrate ? Math.round(t.bitrate / 1000) + " kbit/s" : "", t.rate ? t.rate / 1000 + " kHz" : ""].filter(x => x).join(", "); }
    Timer { id: quiet; interval: 6000; onTriggered: root.note = "" }

    // Where the music is: the service's word, carried on by the clock until the next one
    property real told: 0
    property real pos: 0
    function step(): void { pos = Math.max(0, Math.min(len || 1e9, (cur.pos ?? 0) + (playing ? (Date.now() - told) / 1000 : 0))); }
    property bool fine: false // somebody follows the words or the outline closely
    Timer { running: root.playing && root.on; repeat: true; interval: root.fine ? 100 : 250; onTriggered: root.step() }

    readonly property string artwork: track?.art ?? ""
    onArtworkChanged: { if (artwork.startsWith("/") || !artwork) cover = artwork; else { const a = artwork; ask("spotArt", { url: a }, r => { if (root.artwork === a) root.cover = r.ok ? r.data : ""; }); } }

    Socket {
        id: sock
        path: (Quickshell.env("AETHER_SONORA_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-sonora.sock"
        connected: true
        onConnectedChanged: { root.on = connected; if (connected) root.ask("hello", {}, r => root.info = r.data ?? root.none); else again.restart(); }
        onError: again.restart()
        parser: SplitParser { onRead: line => {
            let m; try { m = JSON.parse(line); } catch (e) { return; }
            if (m.type === "viz") { root.b = m.b; root.w = m.w; root.l = m.l; }
            else if (m.type === "state") { root.told = Date.now(); root.st = m; root.step(); }
            else if (m.type === "reply") { const f = root.waiting[m.id]; delete root.waiting[m.id]; if (!m.ok) root.say(m.error); if (f) try { f(m); } catch (e) { /* the page that asked is gone */ if (!/not defined|global property|of null/.test(String(e))) console.warn(e); } }
            else if (m.type === "library") { root.count = m.count; root.scan = m.scan; root.rev = m.rev; }
            else if (m.type === "note") root.say(m.text);
            else if (m.type === "bye") root.bye();
        } }
    }
    Timer { id: again; interval: 1500; onTriggered: { sock.connected = false; sock.connected = true; } }
}
