pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Installed apps, dock and launcher layout, and which windows belong to which app.
// The application manager (aether-apps) edits the same two files; both sides see changes at once.
Singleton {
    id: root
    readonly property var known: DesktopEntries.applications.values.filter(e => !e.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property alias menu: menu
    property var moving: null // the order while an icon is being dragged
    readonly property var pinned: moving ?? store.pinned

    // ---- launcher
    function named(ids: var): var { const m = {}; for (const e of known) m[e.id] = e; return ids.map(i => m[i]).filter(e => e); }
    readonly property var folders: menu.folders.map(f => ({ id: f.id, name: f.name, folder: true, icon: f.icon ?? "", apps: named(f.apps) })).filter(f => f.apps.length)
    // Everything in the launcher: favourites, folders, then your order, then by name
    readonly property var all: {
        const inside = new Set(); for (const f of folders) for (const a of f.apps) inside.add(a.id);
        const at = (list, id, else_) => { const i = list.indexOf(id); return i < 0 ? else_ : i; };
        const rank = e => at(menu.favourites, e.id, -1) >= 0 ? at(menu.favourites, e.id, 0) - 1e6 : at(menu.order, e.id, 1e6);
        const list = known.filter(e => !menu.hidden.includes(e.id)), fav = list.filter(e => menu.favourites.includes(e.id));
        return [...fav, ...folders, ...list.filter(e => !fav.includes(e) && !inside.has(e.id))].map((e, i) => ({ e, i, r: e.folder ? -1 : rank(e) }))
            .sort((a, b) => a.r - b.r || a.i - b.i).map(x => x.e);
    }
    readonly property var tabs: [["", "All", ""], ...(menu.favourites.length ? [["fav", "Favourites", "star"]] : []), ...(menu.recent && Object.keys(usage.apps).length ? [["recent", "Recent", "history"]] : []), ...menu.groups.map(g => [g.id, g.name, g.icon])]
    function tab(name: string): var {
        if (name === "fav") return named(menu.favourites);
        if (name === "recent") return named(Object.keys(usage.apps).sort((a, b) => usage.apps[b].last - usage.apps[a].last)).filter(e => !menu.norecent.includes(e.id)).slice(0, 18);
        const g = menu.groups.find(g => g.id === name); return g ? named(g.apps) : all;
    }
    function flip(list: string, id: string): void { menu[list] = menu[list].includes(id) ? menu[list].filter(i => i !== id) : [...menu[list], id]; menuFile.writeAdapter(); }
    function manage(section: string, id: string): void { Ui.close(); Quickshell.execDetached([...Panels.cleanEnv, Quickshell.env("HOME") + "/.local/bin/aether-apps", "open", section, id]); }

    // Dock contents: pins first, then other running apps in opening order
    readonly property var dock: {
        const known = DesktopEntries.applications.values.length; // re-run once entries load
        const out = [], byId = {}, within = {};
        for (const id of pinned) {
            const own = store.items[id] ?? {}, f = store.folders[id];
            if (id.startsWith("separator-")) { if (out.length && !out[out.length - 1].separator) out.push({ id, separator: true, name: "", icon: "", windows: [], pinned: true }); continue; }
            if (f) {
                const apps = f.apps.map(a => DesktopEntries.byId(a)).filter(a => a);
                if (!apps.length) continue;
                const it = { id, folder: true, name: f.name, icon: f.icon ?? "", apps, windows: [], pinned: true };
                for (const a of apps) within[a.id] = it;
                out.push(it); continue;
            }
            const e = DesktopEntries.byId(id);
            if (e) { byId[id] = { id, entry: e, name: own.label || e.name, icon: own.icon || e.icon, windows: [], pinned: true }; out.push(byId[id]); }
        }
        if (out.length && out[out.length - 1].separator) out[out.length - 1].last = true;
        for (const w of ToplevelManager.toplevels.values) {
            const e = known ? DesktopEntries.heuristicLookup(w.appId) : null, id = e?.id ?? w.appId;
            if (!byId[id] && within[id]) { within[id].windows.push(w); continue; } // counted on its folder
            if (!byId[id]) { byId[id] = { id, entry: e, name: e?.name ?? w.appId, icon: e?.icon ?? w.appId, windows: [], pinned: false }; out.push(byId[id]); }
            byId[id].windows.push(w);
        }
        const end = out.findIndex(a => a.last); // a separator needs something on both sides
        if (end === out.length - 1 && end >= 0) out.pop();
        return out;
    }

    // uwsm gives each app its own scope, so it outlives a shell restart
    function launch(entry: var): void {
        if (!entry) return;
        usage.apps = Object.assign({}, usage.apps, { [entry.id]: { last: Math.floor(Date.now() / 1000), count: (usage.apps[entry.id]?.count ?? 0) + 1 } });
        usageFile.writeAdapter();
        if (entry.id === "aether-settings") Ui.openControl("");
        else if (entry.id === "btop") Panels.systemMonitor();
        else if (entry.runInTerminal) Panels.app(["kitty", "--class", entry.id, "-e", ...entry.command]); // own class, so the dock can tell it apart
        else Panels.app([entry.id + ".desktop"]);
    }
    // From the dock, where an app can have arguments of its own
    function start(app: var): void {
        const more = store.items[app.id]?.argv ?? [], e = app.entry;
        if (!more.length || !e) return launch(e);
        const cmd = [...e.command.filter(c => !c.startsWith("@@")), ...more], dir = e.workingDirectory ? ["env", "-C", e.workingDirectory] : [];
        Panels.app([...dir, ...(e.runInTerminal ? ["kitty", "--class", e.id, "-e"] : []), ...cmd]);
    }
    function activate(app: var): void {
        const w = app.windows;
        if (!w.length || store.items[app.id]?.open === "new") return start(app);
        const i = w.findIndex(x => x.activated);
        Compositor.focusWindow(w[(i + 1) % w.length]); // focus, or step through its windows
    }
    function togglePin(id: string): void {
        const f = store.folders[id];
        if (f) { // a folder dissolves into its apps
            const l = [...store.pinned], rest = Object.assign({}, store.folders); delete rest[id];
            l.splice(l.indexOf(id), 1, ...f.apps.filter(a => !l.includes(a))); store.folders = rest; store.pinned = l;
        } else store.pinned = store.pinned.includes(id) ? store.pinned.filter(p => p !== id) : [...store.pinned, id];
        file.writeAdapter();
    }
    // Dragging in the dock: "moving" changes at once, the file only when the icon is let go
    function move(id: string, target: string): void {
        const l = [...pinned], a = l.indexOf(id), b = l.indexOf(target);
        if (a < 0 || b < 0 || a === b) return;
        l.splice(b, 0, l.splice(a, 1)[0]); moving = l;
    }
    function settle(): void { if (!moving) return; store.pinned = moving; moving = null; file.writeAdapter(); }
    function search(query: string): var {
        const q = query.trim().toLowerCase();
        if (!q) return all;
        const score = e => {
            const n = e.name.toLowerCase(), extra = [e.genericName, e.comment, ...(e.keywords ?? [])].join(" ").toLowerCase();
            if (n === q) return 100;
            if (n.startsWith(q)) return 80;
            if (n.split(/[\s\-_.]+/).some(p => p.startsWith(q))) return 60;
            if (n.includes(q)) return 40;
            if (extra.split(/[\s;,]+/).some(p => p.startsWith(q))) return 20;
            let i = 0; for (const c of n) if (c === q[i]) i++; // loose letters: "ffx"
            return i === q.length ? 5 : 0;
        };
        const often = e => usage.apps[e.id]?.count ?? 0;
        return known.filter(e => !menu.unsearchable.includes(e.id)).map(e => ({ e, s: score(e) })).filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s || often(b.e) - often(a.e) || a.e.name.localeCompare(b.e.name)).map(x => x.e);
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/aether-shell/dock.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: e => { if (e === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: store
            property list<string> pinned: ["firefox", "org.kde.dolphin", "kitty", "org.gnome.TextEditor", "org.gnome.Calculator"]
            property var items: ({})   // per pin: icon, label, args, open
            property var folders: ({}) // "folder-1": { name, icon, apps }
        }
    }
    FileView {
        id: menuFile
        path: Quickshell.env("HOME") + "/.config/aether-shell/launcher.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: reload()
        JsonAdapter {
            id: menu
            property var hidden: []       // not in the launcher, still installed
            property var unsearchable: [] // not in its search
            property var norecent: []
            property var favourites: []
            property var order: []
            property var groups: []       // tabs: { id, name, icon, apps }
            property var folders: []      // tiles: { id, name, icon, apps }
            property bool recent: true
        }
    }
    FileView { // when you last started what, from the dock or launcher; stays on this computer
        id: usageFile
        path: Quickshell.env("HOME") + "/.local/state/aether-shell/usage.json"
        blockLoading: true; printErrors: false; atomicWrites: true
        JsonAdapter { id: usage; property var apps: ({}) }
    }
}
