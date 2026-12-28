pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The session's notification server, its history and its rules (NotifConf).
// History outlives a restart in ~/.local/state/aether-shell/notifications.json, readable by you only.
Singleton {
    id: root
    property var history: []  // newest first
    property var toasts: []   // currently popping up
    readonly property int unread: history.filter(e => e.unread && e.rank > 0).length
    property int replyTo: 0   // key of the one whose reply field should open
    readonly property bool dnd: Settings.dnd
    readonly property string dndText: !dnd ? "Off" : Settings.dndUntil > 0 ? "Until " + Qt.formatTime(new Date(Settings.dndUntil), "HH:mm") : "On"
    function setDnd(on: bool, until: real): void { Settings.dnd = on; Settings.dndUntil = on ? until : 0; Settings.save(); if (on) toasts = toasts.filter(t => t.critical); }
    function toggleDnd(): void { setDnd(!dnd, 0); }
    Timer { running: root.dnd && Settings.dndUntil > 0; interval: 15000; repeat: true; triggeredOnStart: true; onTriggered: if (Date.now() >= Settings.dndUntil) root.setDnd(false, 0) }

    component Entry: QtObject {
        property int key
        property var live: null
        property string id        // which app, for groups and rules
        property string desktop
        property string app
        property string summary
        property string body
        property string icon
        property string image
        property bool critical
        property bool unread: true
        property int seconds
        property date time
        readonly property int rank: critical ? 3 : ({ high: 2, low: 0 })[NotifConf.rule(id).level] ?? 1
    }
    Component { id: entryComponent; Entry {} }
    property int nextKey: 1

    // ---- groups: one for each app; urgent first, then important, then the rest, quiet ones last
    readonly property var groups: {
        const by = {}; for (const e of history) (by[e.id] = by[e.id] ?? []).push(e);
        const l = Object.keys(by).map(id => ({ id, app: by[id][0].app, icon: by[id][0].icon, entries: by[id], rank: Math.max(...by[id].map(e => e.rank)), time: by[id][0].time.getTime() }));
        l.sort((a, b) => b.rank - a.rank || b.time - a.time);
        const names = ["Quiet", l.some(g => g.rank > 1) ? "Others" : "", "Important", "Urgent"]; let last = -1;
        for (const g of l) { g.heading = g.rank === last ? "" : names[g.rank]; last = g.rank; }
        return l;
    }
    readonly property var groupIds: groups.map(g => g.id)
    function group(id: string): var { return groups.find(g => g.id === id) ?? null; }

    function clean(s: string): string { return s.replace(/<img[^>]*>?/gi, "").trim(); }
    function fill(e: var, n: var): void {
        const d = DesktopEntries.heuristicLookup(n.desktopEntry || n.appName);
        e.live = n; e.app = d?.name ?? (n.appName || "System"); e.desktop = d?.id ?? ""; e.id = (d?.id || n.desktopEntry || n.appName || "system").toLowerCase();
        e.summary = n.summary; e.body = clean(n.body);
        // Apps often send their icon in the picture field; treat it as an icon
        const themed = n.image.startsWith("image://icon/") ? n.image.slice(13).split("?")[0] : "";
        e.icon = n.appIcon || themed || d?.icon || ""; e.image = themed ? "" : n.image; e.critical = n.urgency === NotificationUrgency.Critical;
        e.seconds = e.critical ? 0 : n.expireTimeout > 0 ? Math.max(2, n.expireTimeout / 1000) : Settings.toastSeconds; e.time = new Date();
    }
    function forget(list: var): void {
        toasts = toasts.filter(t => !list.includes(t)); history = history.filter(h => !list.includes(h));
        for (const e of list) { if (e.live) e.live.dismiss(); e.destroy(1500); }
        later.restart();
    }
    function remove(e: var): void { if (e) forget([e]); }
    function clearGroup(id: string): void { forget(history.filter(e => e.id === id)); }
    function clearAll(): void { forget(history.slice()); }
    function hideToast(e: var): void { toasts = toasts.filter(t => t !== e); }
    function markRead(): void { for (const e of history) e.unread = false; later.restart(); }
    function invoke(e: var, action: var): void { const stays = e.live?.resident ?? false; action.invoke(); if (!stays) remove(e); }
    function reply(e: var, words: string): bool {
        if (!e?.live?.hasInlineReply || !words.trim()) return false;
        const stays = e.live.resident; e.live.sendInlineReply(words.trim()); if (!stays) remove(e); return true;
    }
    function askReply(e: var): void { replyTo = e.key; if (!Ui.centerOpen) Ui.openCenter(""); }
    // The app's own reaction if there is one; also brings its window to the front, or starts it for an old notification
    function open(e: var): void {
        const a = e.live?.actions.find(x => x.identifier === "default"), was = e.live !== null, id = e.desktop;
        if (a) a.invoke();
        remove(e);
        if (!id) return;
        let w = null; for (const a of Apps.dock) for (const x of a.windows) if (!w && (x.appId === id || DesktopEntries.heuristicLookup(x.appId)?.id === id)) w = x;
        if (w) Compositor.focusWindow(w); else if (!was) Apps.launch(DesktopEntries.byId(id));
        if (w || !was) Ui.close();
    }

    // ---- sound
    property real rang: 0
    function ring(name: string): void {
        if (Date.now() - rang < 500) return; rang = Date.now();
        Quickshell.execDetached(["pw-play", "--media-role", "Notification", "--volume", NotifConf.volume.toFixed(2), "/usr/share/sounds/freedesktop/stereo/" + name + ".oga"]);
    }

    NotificationServer {
        keepOnReload: false
        persistenceSupported: true
        bodySupported: true; bodyMarkupSupported: true; bodyHyperlinksSupported: true; actionsSupported: true; imageSupported: true; inlineReplySupported: true
        onNotification: n => {
            const e = entryComponent.createObject(root, { key: root.nextKey++ });
            root.fill(e, n);
            const r = NotifConf.rule(e.id);
            if (r.block) { e.live = null; e.destroy(); return; } // not tracked: the server closes it
            n.tracked = true;
            n.closed.connect(() => { e.live = null; root.hideToast(e); });
            const refresh = () => { if (e.live) { root.fill(e, n); later.restart(); } };
            n.summaryChanged.connect(refresh); n.bodyChanged.connect(refresh);
            const quiet = root.dnd && !r.through && !(e.critical && NotifConf.urgentThrough);
            if (Ui.centerOpen) e.unread = false;
            if (!n.transient) { root.history = [e, ...root.history]; root.trim(); later.restart(); }
            if (!quiet && !Ui.centerOpen && (e.critical || r.popup && r.level !== "low")) root.toasts = [e, ...root.toasts].slice(0, 4);
            if (!quiet && NotifConf.sound && r.sound && r.level !== "low" && !n.hints["suppress-sound"]) root.ring(e.critical ? "dialog-warning" : NotifConf.tone);
        }
    }
    Connections { target: Ui; function onCenterOpenChanged() { if (Ui.centerOpen) root.toasts = []; else { root.markRead(); root.replyTo = 0; } } }

    // ---- history on disk
    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/aether-shell"
    function trim(): void {
        const span = NotifConf.spans[NotifConf.keep], old = history.filter((e, i) => i >= 200 || span > 0 && Date.now() - e.time.getTime() > span);
        if (old.length) forget(old);
    }
    function write(): void {
        const l = NotifConf.keep === "session" ? [] : history.map(e => ({ id: e.id, desktop: e.desktop, app: e.app, icon: e.icon, image: e.image.startsWith("/") || e.image.startsWith("file:") ? e.image : "", summary: e.summary, body: e.body, critical: e.critical, unread: e.unread, time: e.time.getTime() }));
        file.setText(JSON.stringify(l) + "\n");
    }
    Timer { id: later; interval: 700; onTriggered: root.write() }
    Timer { interval: 1800000; running: true; repeat: true; onTriggered: root.trim() }
    Connections { target: NotifConf; function onKeepChanged() { root.trim(); later.restart(); } }
    Process { id: folder; running: true; command: ["install", "-d", "-m", "700", root.dir] }
    FileView { id: file; path: root.dir + "/notifications.json"; blockLoading: true; atomicWrites: true; printErrors: false }
    Component.onCompleted: {
        let l = []; try { l = JSON.parse(file.text()); } catch (e) {}
        if (!Array.isArray(l)) return;
        history = [...history, ...l.map(o => entryComponent.createObject(root, Object.assign({}, o, { key: root.nextKey++, time: new Date(o.time) })))];
        trim();
    }
}
