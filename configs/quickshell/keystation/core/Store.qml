pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Everything the pages show. Refreshed after each change and when Hyprland re-reads its configuration.
Singleton {
    id: root
    property var items: []
    property var byId: ({})
    property var conflicts: []
    property var stats: ({})
    property var cats: []
    property var trouble: []
    property var profile: ({ id: "", title: "" })
    property var catalog: ({ kinds: [], cats: [], apps: [] })
    property var layout: ({})
    property bool ready: false
    property string failed: ""
    signal fresh()
    function take(v: var): void {
        const map = {}; for (const i of v.items) map[i.id] = i;
        byId = map; conflicts = v.conflicts; stats = v.stats; cats = v.cats; trouble = v.trouble; profile = v.profile; items = v.items;
        ready = true; failed = ""; if (Nav.sel && !map[Nav.sel]) Nav.sel = "";
        fresh();
    }
    function load(again: bool): void { Api.call(again ? "refresh" : "view", null, take, e => { failed = e; }); }
    // Something that changes shortcuts: shows the result, with a way back
    function change(method: string, params: var, done: var, failed: var): void {
        if (Nav.busy) return;
        Nav.busy = true;
        Api.call(method, params, r => { Nav.busy = false; mine = Date.now(); if (r.view) take(r.view); if (r.note) Nav.say(r.note, false, method !== "undo"); if (done) done(r); },
            (e, info) => { Nav.busy = false; if (failed) failed(e, info); else Nav.say(e, true); });
    }
    property real mine: 0 // our own changes need no second look
    Component.onCompleted: { load(false); Api.call("layout", null, r => layout = r); Api.call("catalog", null, r => catalog = r); }
    Socket { // Hyprland says when it has re-read its files; nothing is polled
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket2.sock`
        connected: true
        parser: SplitParser { onRead: line => { if (line.startsWith("configreloaded") && Date.now() - root.mine > 1200) settle.restart(); } }
    }
    Timer { id: settle; interval: 350; onTriggered: root.load(true) }

    readonly property var filters: [["all", "All"], ["desktop", "Desktop"], ["app", "In applications"], ["changed", "Changed"], ["custom", "Your own"], ["off", "Turned off"], ["recent", "Last 7 days"], ["problem", "Problems"]]
    function passes(i: var, f: string): bool {
        switch (f) {
        case "desktop": return i.src !== "app";
        case "app": return i.src === "app";
        case "changed": return i.state !== "original";
        case "custom": return i.state === "custom";
        case "editable": return i.editable;
        case "off": return !i.on;
        case "recent": return i.time > Date.now() / 1000 - 604800;
        case "problem": return i.problem !== "" || i.clash;
        }
        return true;
    }
    readonly property var icons: ({ "System": "settings", "Window Management": "web_asset", "Workspaces": "view_carousel", "Applications": "apps", "Dock": "dock_to_bottom", "Status Bar": "toolbar", "Media Controls": "music_note", "Audio": "volume_up", "Display": "desktop_windows",
        "Screenshots": "screenshot_region", "Clipboard": "content_paste", "Navigation": "near_me", "File Management": "folder", "Development": "code", "Custom": "bolt" })
}
