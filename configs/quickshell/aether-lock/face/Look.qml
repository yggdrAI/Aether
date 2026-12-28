pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

// What you choose for the lock screen: ~/.config/aether-shell/lock.json. The glass itself (opacity,
// tint, border, corners) is with the rest of the desktop's, in theme.json under parts.lock.
Singleton {
    id: root
    readonly property var defaults: ({
        layout: "centre", // centre, left, split, card
        wall: { source: { type: "desktop" }, live: true, blur: 0.12, dim: 0.18, drift: false },
        clock: { h12: false, seconds: false, date: true, day: true, font: "Inter Display", size: 148, weight: 600, spacing: -4, x: 0, y: 0, align: "auto" },
        colour: { ink: "auto", hue: -1 }, // auto, white, black; hue -1 follows the desktop
        login: { style: "invisible", avatar: "", name: "", hide: true }, // invisible, field
        info: { battery: true, wifi: true, weather: false },
        weather: { place: "", lat: null, lon: null, fahrenheit: false },
        notes: { show: "apps", blocked: [] }, // off, count, apps, full
        motion: true
    })
    property var c: defaults
    readonly property bool moves: c.motion && Theme.motionOn && !Theme.reduced // here, and for the whole desktop
    function merge(base: var, over: var): var {
        const out = Object.assign({}, base);
        for (const k in over) if (k in base) { const b = base[k], o = over[k]; out[k] = b && o && typeof b === "object" && typeof o === "object" && !Array.isArray(b) && k !== "source" ? merge(b, o) : b === null || k === "source" || typeof b === typeof o ? o : b; }
        return out;
    }
    function put(group: string, key: string, v: var): void {
        const n = JSON.parse(JSON.stringify(c)); if (group) n[group][key] = v; else n[key] = v;
        c = n; save.restart();
    }
    function reset(): void { c = defaults; save.restart(); }
    Timer { id: save; interval: 150; onTriggered: file.setText(JSON.stringify(root.c, null, 2) + "\n") }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/aether-shell/lock.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: if (!save.running) reload()
        onLoaded: try { root.c = root.merge(root.defaults, JSON.parse(text())); } catch (e) { console.warn("lock.json could not be read, using the usual look"); }
    }
    Component.onCompleted: file.text()

    // Prepared by the wallpaper engine: { "*": picture, "eDP-1": picture, weather }
    property var ready: ({})
    FileView {
        path: (Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-lock-wall.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: try { root.ready = JSON.parse(text()); } catch (e) {}
    }
    // Prepared by the shell, already without what you want hidden: { count, list: [{ app, icon, title, text }], apps }
    property var notes: ({ count: 0, list: [], apps: [] })
    FileView {
        path: (Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-lock-notes.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: try { root.notes = JSON.parse(text()); } catch (e) {}
    }
    function url(p: string): string { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
}
