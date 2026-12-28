import QtQuick
import Quickshell
import Quickshell.Io

// Writes down what the lock screen may show of the unread notifications. What is to stay private
// (~/.config/aether-shell/lock.json, "notes") is left out here, so the lock screen never has it.
Scope {
    id: root
    property var look: ({ show: "apps", blocked: [] })
    FileView {
        path: Quickshell.env("HOME") + "/.config/aether-shell/lock.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: try { root.look = Object.assign({ show: "apps", blocked: [] }, JSON.parse(text()).notes); } catch (e) {}
    }
    readonly property string words: {
        const n = look, all = Notifs.history, open = n.show === "off" || Notifs.dnd ? [] : all.filter(e => e && e.unread && e.rank > 0 && !n.blocked.includes(e.app));
        const icon = e => !e.icon ? "" : e.icon.startsWith("/") ? "file://" + e.icon : e.icon.includes(":") ? e.icon : Quickshell.iconPath(e.icon, true);
        const out = { count: open.length, list: [], apps: [...new Set(all.filter(e => e).map(e => e.app))] };
        if (n.show === "full") out.list = open.slice(0, 3).map(e => ({ app: e.app, icon: icon(e), title: e.summary, text: e.body.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").slice(0, 160) }));
        else if (n.show === "apps") { const by = {}; for (const e of open) { if (!by[e.app]) by[e.app] = [e, 0]; by[e.app][1]++; } out.list = Object.values(by).slice(0, 3).map(b => ({ app: b[0].app, icon: icon(b[0]), n: b[1], title: b[0].app + (b[1] > 1 ? `  ·  ${b[1]}` : ""), text: "" })); }
        return JSON.stringify(out);
    }
    onWordsChanged: later.restart()
    Component.onCompleted: later.restart()
    Timer { id: later; interval: 60; onTriggered: file.setText(root.words) }
    FileView { id: file; path: (Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-lock-notes.json"; atomicWrites: true; printErrors: false }
}
