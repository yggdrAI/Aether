pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
// The line to the service. systemd starts it when this connects.
Singleton {
    id: root
    property bool on: false
    property bool lost: false          // tried for a while and nobody answers
    property var conf: ({})
    property var caps: ({})
    property var st: ({ phase: "idle" })
    property var outputs: []
    property string shotDir: ""
    property string recDir: ""
    property real room: 0
    property string note: ""
    property bool bad: false
    property int rev: 0                // the library changed
    readonly property string phase: st.phase ?? "idle"
    readonly property bool busy: phase !== "idle" && phase !== "delay"
    readonly property bool running: phase === "recording"
    property real tick: 0
    readonly property real elapsed: { tick; return running ? (st.elapsed ?? 0) + Math.max(0, Date.now() / 1000 - st.at) : st.elapsed ?? 0; }
    Timer { running: root.running; interval: 250; repeat: true; onTriggered: root.tick++ }
    property int rid: 0
    property var waiting: ({})
    property var queue: []
    function send(o: var): void { if (!sock.connected) { queue.push(o); return; } sock.write(JSON.stringify(o) + "\n"); sock.flush(); }
    function ask(o: var, then: var): void { rid++; waiting[rid] = [then ?? null, o.do]; send(Object.assign({ rid }, o)); }
    // The same, and a mistake is told at the bottom of the window
    function go(o: var, then: var): void { ask(o, (d, e) => { if (e) { if (e !== "Cancelled") say(e, true); } else if (then) then(d); }); }
    function dropped(): void { const l = waiting; waiting = {}; for (const k in l) { const f = l[k][0]; if (f) f(null, "The service was restarted"); } }
    function set(k: string, v: var): void { conf = Object.assign({}, conf, { [k]: v }); go({ do: "set", key: k, value: v }); }
    function say(t: string, wrong: var): void { note = t; bad = !!wrong; quiet.restart(); }
    Timer { id: quiet; interval: root.bad ? 7000 : 3500; onTriggered: root.note = "" }
    property var question: null
    function confirm(q: var, then: var): void { question = Object.assign({ then }, q); }
    function hello(): void { ask({ do: "hello" }, (d, e) => { if (!d) { root.say(e ?? "", true); return; } conf = d.conf; caps = d.caps; st = d.state; outputs = d.outputs; shotDir = d.shotDir; recDir = d.recDir; room = d.free; on = true; }); }
    Socket {
        id: sock
        path: (Quickshell.env("AETHER_CAPTURE_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR") + "/aether-capture") + ".sock"
        connected: true
        onConnectedChanged: if (connected) { root.lost = false; giveUp.stop(); write('{"do":"watch"}\n'); flush(); root.hello(); const q = root.queue; root.queue = []; for (const o of q) root.send(o); } else { root.on = false; root.dropped(); again.restart(); }
        parser: SplitParser { onRead: l => {
            let m; try { m = JSON.parse(l); } catch (e) { return; }
            if (m.type === "state") root.st = m; else if (m.type === "changed") later.restart(); else if (m.type === "conf") root.conf = m.conf; else if (m.type === "fail") root.say(m.title + ". " + m.text, true);
            else if (m.type === "reply") { const w = root.waiting[m.rid]; delete root.waiting[m.rid]; const f = w ? w[0] : null; if (f) f(m.data, m.error); }
        } }
    }
    Timer { id: later; interval: 60; onTriggered: root.rev++ }
    Timer { id: again; interval: 700; onTriggered: sock.connected = true }
    Timer { id: giveUp; interval: 4000; running: true; onTriggered: root.lost = !root.on }
}
