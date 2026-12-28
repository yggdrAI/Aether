pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Everything you can change (config.json) and what the engine remembers (state.json).
// Only the engine writes these. Hand edits to config.json are picked up when saved.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string root_: home + "/Pictures/Wallpapers"
    readonly property var defaults: ({
        live: true, mute: true,
        perWorkspace: true, perMonitor: true,
        // "MONITOR:WORKSPACE" -> { type: wallpaper | collection | slideshow | schedule, id }. "*" means any.
        assign: {},
        wallpapers: {}, // per-file choices: fit, zoom, x, y, volume, speed, smooth. "MONITOR|path" is for one display
        favourites: [], excluded: [],
        collections: [], slideshows: [], schedules: [],
        transition: { type: "crossfade", workspaceMs: 420, changeMs: 1100, pool: ["crossfade", "wipe", "wave", "grow", "center"], perWorkspace: {} },
        slideshow: { paused: false, minutes: 30, order: "shuffle" },
        performance: { pause: "fullscreen", battery: true, holdShows: true, shaderFps: 30, shaderScale: 1, maxHeight: 1080, maxFps: 60, preload: true },
        automation: { onWorkspace: false, randomOnStart: false, connect: { enabled: false, source: null } },
        theme: { terminal: false },
        look: { grey: false, dim: 0 },
        location: { lat: null, lon: null },
        folders: []
    })
    property var c: defaults
    property var state: ({ slides: {}, recent: [], monitors: {} })
    property bool loaded: false

    function merge(base: var, over: var): var {
        const out = Object.assign({}, base);
        for (const k in over) {
            const b = base[k], o = over[k];
            const nested = b && typeof b === "object" && !Array.isArray(b) && o && typeof o === "object" && !Array.isArray(o);
            if (nested) out[k] = merge(b, o); else if (b === undefined || b === null || typeof b === typeof o) out[k] = o;
        }
        return out;
    }
    function edit(fn: var): void {
        const next = JSON.parse(JSON.stringify(c));
        fn(next);
        c = next; saver.restart();
    }
    function touchState(): void { stateSaver.restart(); }
    function flush(): void { if (saver.running) { saver.stop(); saver.triggered(); } if (stateSaver.running) { stateSaver.stop(); stateSaver.triggered(); } }
    function read(): void {
        const text = file.text();
        if (!text.trim()) return;
        try { c = merge(defaults, JSON.parse(text)); }
        catch (e) { console.warn("config.json is not valid JSON, keeping the current settings:", e); }
    }

    Timer { id: saver; interval: 120; onTriggered: { file.mine = JSON.stringify(root.c, null, 2) + "\n"; file.setText(file.mine); } }
    Timer { id: stateSaver; interval: 1500; onTriggered: stateFile.setText(JSON.stringify(root.state)) }
    FileView {
        id: file
        property string mine: ""
        path: root.home + "/.config/aether-wall/config.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true; blockWrites: true
        onFileChanged: reload()
        onLoaded: if (root.loaded && text() !== mine) root.read()
    }
    FileView {
        id: stateFile
        path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/aether-wall/state.json"
        blockLoading: true; printErrors: false; atomicWrites: true; blockWrites: true
    }
    Component.onCompleted: {
        read();
        try { state = Object.assign(state, JSON.parse(stateFile.text() || "{}")); } catch (e) { console.warn("state.json was unreadable, starting fresh"); }
        loaded = true;
    }
    Component.onDestruction: flush()
}
