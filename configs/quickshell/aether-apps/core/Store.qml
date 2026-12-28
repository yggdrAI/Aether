pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland

// Lists several pages share. Loaded when first needed, again only when something changed.
Singleton {
    id: root
    property var apps: []
    property var layout: ({ dock: { pinned: [], items: {}, folders: {} }, launcher: { hidden: [], favourites: [], order: [], groups: [], folders: [], unsearchable: [], norecent: [], recent: true } })
    property var updates: ({ repo: [], aur: [], flatpak: [], time: 0, errors: [], restart: "", security: 0 })
    property var settings: null
    property var tools: ({ flatpak: false, aur: "" })
    property bool loaded: false
    property bool checking: false
    readonly property var byId: { const m = {}; for (const a of apps) m[a.id] = a; return m; }
    readonly property int updateCount: updates.repo.length + updates.aur.length + updates.flatpak.length
    // Open windows, matched to applications the way the dock does it
    readonly property var running: {
        const m = {}, known = DesktopEntries.applications.values.length;
        for (const w of ToplevelManager.toplevels.values) { const id = DesktopEntries.heuristicLookup(w.appId)?.id ?? w.appId; (m[id] = m[id] ?? []).push(w); }
        return m;
    }
    function load(): void {
        Api.call("apps", null, r => { apps = r; loaded = true; });
        Api.call("layout", null, r => layout = r);
        Api.call("updates", null, r => updates = r);
        Api.call("tools", null, r => tools = r);
        if (!settings) Api.call("settings", null, r => settings = r);
    }
    function set(path: string, value: var): void { Api.act("settings.set", { path, value }, r => settings = r); }
    function check(): void { if (checking) return; checking = true; Api.call("updates.check", null, r => { checking = false; updates = r; if (r.errors.length) Nav.say(r.errors[0], true); }, e => { checking = false; Nav.say(e, true); }); }
    readonly property list<string> clean: ["env", "-u", "MALLOC_CONF", "-u", "__EGL_VENDOR_LIBRARY_FILENAMES", "-u", "QT_LOGGING_RULES"]
    function launch(id: string): void {
        Quickshell.execDetached([...clean, "qs", "-c", "aether", "ipc", "call", "apps", "launch", id]); Nav.say(`Starting ${byId[id]?.name ?? id}`);
    }
    function focus(id: string): void { Quickshell.execDetached(["qs", "-c", "aether", "ipc", "call", "apps", "focus", id]); }
    function openPath(p: string): void { Quickshell.execDetached([...clean, "xdg-open", p]); }
    function home(p: string): string { return p.replace(Quickshell.env("HOME"), "~"); }
    Component.onCompleted: load()
    Timer { id: soon; interval: 120; onTriggered: root.load() }
    Connections { target: Api; function onChanged(what) { soon.restart(); } }
}
