pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The backend: one JSON object per line over a private socket. systemd starts it when we connect.
Singleton {
    id: root
    property var jobs: []
    property bool ready: socket.connected
    property var waiting: ({})
    property var held: []
    property int next: 1
    property int tries: 0
    signal changed(string what)
    readonly property var active: jobs.find(j => j.state === "running") ?? jobs.find(j => j.state === "queued") ?? null

    function call(method: string, params: var, done: var, failed: var): void {
        const id = next++, line = JSON.stringify({ id, method, params: params ?? {} }) + "\n";
        waiting[id] = { done, failed };
        if (socket.connected) { socket.write(line); socket.flush(); } else held.push(line);
    }
    // For things a person pressed: problems are shown
    function act(method: string, params: var, done: var): void { call(method, params, r => { if (done) done(r); }, e => Nav.say(e, true)); }
    function plan(method: string, params: var): void {
        if (Nav.thinking) return;
        Nav.thinking = true;
        call(method, params, p => { Nav.thinking = false; Nav.review = p; }, e => { Nav.thinking = false; Nav.say(e, true); });
    }
    function hear(line: string): void {
        const m = JSON.parse(line);
        if (m.event === "jobs") jobs = m.data;
        else if (m.event === "job") jobs = jobs.map(j => j.id === m.data.id ? m.data : j);
        else if (m.event === "changed") changed(m.data ?? "");
        else if (m.id) {
            const w = waiting[m.id]; delete waiting[m.id];
            if (!w) return;
            if (m.error !== undefined) { if (w.failed) w.failed(m.error); else console.warn(m.error); }
            else if (w.done) { try { w.done(m.result); } catch (e) { if (!/Invalid write|of null/.test(String(e))) console.warn(e, e.stack); } }
        }
    }
    Socket {
        id: socket
        path: Quickshell.env("AETHER_APPS_SOCKET") || Quickshell.env("XDG_RUNTIME_DIR") + "/aether-apps.sock"
        connected: true
        parser: SplitParser { onRead: line => root.hear(line) }
        onConnectionStateChanged: {
            if (connected) { root.tries = 0; for (const l of root.held) write(l); flush(); root.held = []; return; }
            const lost = Object.values(root.waiting); root.waiting = {};
            for (const w of lost) if (w.failed) w.failed("The connection to the backend was lost");
            retry.restart();
        }
        onError: retry.restart()
    }
    Timer { id: retry; interval: 700; onTriggered: { if (++root.tries < 12) { socket.connected = false; socket.connected = true; } else Nav.say("The backend does not start. Run: aether-apps log", true); } }

    function size(n: real): string {
        for (const u of ["B", "KB", "MB", "GB"]) { if (Math.abs(n) < 1000) return (u === "B" || u === "KB" || n >= 100 ? n.toFixed(0) : n.toFixed(1)) + " " + u; n /= 1000; }
        return n.toFixed(1) + " TB";
    }
    function when(t: real): string {
        if (!t) return "–";
        const d = new Date(t * 1000), days = Math.floor((new Date().setHours(0, 0, 0, 0) - new Date(d).setHours(0, 0, 0, 0)) / 86400000);
        return days <= 0 ? "Today " + Qt.formatTime(d, "hh:mm") : days === 1 ? "Yesterday" : days < 7 ? Qt.formatDate(d, "dddd") : Qt.formatDate(d, "d MMM yyyy");
    }
    readonly property var sources: ({ cachyos: "CachyOS", arch: "Arch", aur: "AUR", flatpak: "Flatpak", appimage: "AppImage", shortcut: "Shortcut", user: "Your own", other: "Other repository", foreign: "Not in a repository" })
}
