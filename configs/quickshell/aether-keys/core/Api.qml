pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The backend: a program started with the window and gone with it. One JSON object per line.
Singleton {
    id: root
    property var waiting: ({})
    property int next: 1
    property bool down: false
    function call(method: string, params: var, done: var, failed: var): void {
        const id = next++; waiting[id] = { done, failed };
        const line = JSON.stringify({ id, method, params: params ?? {} }) + "\n";
        if (server.up) server.write(line); else server.queue.push(line);
    }
    // For things a person pressed: problems are shown
    function act(method: string, params: var, done: var): void { call(method, params, r => { if (done) done(r); }, e => Nav.say(e, true)); }
    function hear(line: string): void {
        const m = JSON.parse(line), w = waiting[m.id]; delete waiting[m.id];
        if (!w) return;
        if (m.error !== undefined) { if (w.failed) w.failed(m.error, m.info ?? {}); else console.warn(m.error); }
        else if (w.done) { try { w.done(m.result); } catch (e) { if (!/Invalid write|of null/.test(String(e))) console.warn(e, e.stack); } }
    }
    function when(t: real): string {
        if (!t) return "–";
        const d = new Date(t * 1000), days = Math.floor((new Date().setHours(0, 0, 0, 0) - new Date(d).setHours(0, 0, 0, 0)) / 86400000);
        return (days <= 0 ? "Today" : days === 1 ? "Yesterday" : Qt.formatDate(d, days < 300 ? "d MMM" : "d MMM yyyy")) + " " + Qt.formatTime(d, "hh:mm");
    }
    Process {
        id: server
        running: true; stdinEnabled: true
        property bool up: false
        property var queue: [] // asked before the program had started
        onStarted: { up = true; for (const l of queue) write(l); queue = []; }
        command: ["python3", "-m", "aether-keys", "serve"]
        workingDirectory: Quickshell.env("HOME") + "/.local/share/aether-keys"
        stdout: SplitParser { onRead: line => root.hear(line) }
        stderr: SplitParser { onRead: line => console.warn("backend:", line) }
        onExited: { root.down = true; Nav.say("Aether Keys's backend stopped. Close the window and open it again.", true); }
    }
}
