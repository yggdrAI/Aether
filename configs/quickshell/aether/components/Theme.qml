pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The one source for how the desktop looks. Bar, dock, panels, the apps' windows, window borders
// and the lock screen all take their colours from here (Hyprland's through services/Skin.qml).
//   ~/.config/aether-shell/theme.json    what you choose: mode, the sliders, and per component ("parts")
//   ~/.config/aether-shell/palette.json  colours of the wallpaper, written by the wallpaper engine
// What lies behind the glass comes from Under.qml.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME") + "/.config/aether-shell/"
    readonly property var modes: [["dynamic", "Dynamic", "palette"], ["dark", "Dark", "dark_mode"], ["light", "Light", "light_mode"], ["aether", "Aether", "contrast"], ["custom", "Custom", "tune"]]
    readonly property var parts: [["bar", "Status bar"], ["popovers", "Status menus"], ["dock", "Dock"], ["previews", "Dock previews"], ["launcher", "Launcher"], ["center", "Notifications and Control Center"], ["toasts", "Notifications"], ["switcher", "App switcher"], ["overview", "Window overview"], ["snap", "Snap layouts"], ["osd", "Volume and brightness"], ["menus", "Context menus"], ["dialogs", "Dialogs and overlays"], ["aether-wall", "Wallpapers"], ["aether-apps", "Applications"], ["aether-keys", "Shortcuts"], ["files", "Files (Dolphin)"], ["aether-omen", "Aether Omen"], ["lock", "Lock screen"]]
    readonly property var knobs: ({ opacity: [0.4, 1.6, 1], tint: [0, 2, 1], border: [0, 2, 1], radius: [6, 40, 24], shadow: [0, 1.5, 1], highlight: [0, 2, 1], blur: [0, 14, 6] }) // from, to, normal
    readonly property alias mode: store.mode
    readonly property alias blur: store.blur
    readonly property alias own: store.parts // what single components have of their own
    readonly property alias hue: store.hue
    readonly property alias strength: store.strength
    readonly property alias bright: store.bright
    function setMode(name: string): bool {
        if (!modes.some(m => m[0] === name)) return false;
        store.mode = name; save.restart(); return true;
    }
    function knob(part: string, key: string): var { return store.parts[part]?.[key] ?? store[key]; }
    function set(part: string, key: string, value: var): void { // part "" is everything; undefined goes back to the shared value
        if (!part) store[key] = value;
        else {
            const all = Object.assign({}, store.parts), one = Object.assign({}, all[part] ?? {});
            if (value === undefined) delete one[key]; else one[key] = value;
            if (Object.keys(one).length) all[part] = one; else delete all[part];
            store.parts = all;
        }
        save.restart();
    }
    function release(part: string): void { const all = Object.assign({}, store.parts); delete all[part]; store.parts = all; save.restart(); }
    function reset(): void { for (const k in knobs) store[k] = knobs[k][2]; store.parts = ({}); save.restart(); }
    // Status bar and dock have no background unless asked for: icons straight on what is behind them
    function clear(part: string): bool { return (part === "bar" || part === "dock") && store.parts[part]?.style !== "glass"; }
    Timer { id: save; interval: 120; onTriggered: file.writeAdapter() }
    FileView {
        id: file
        path: root.home + "theme.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: if (!save.running) reload()
        JsonAdapter {
            id: store
            property string mode: "dynamic"
            property real opacity: 1    // of the glass: 0.6 is clearer, 1.4 more solid
            property int blur: 6        // size of Hyprland's blur, 0 for none
            property real tint: 1       // how much colour the glass takes from what is behind it
            property real border: 1     // fine line around it
            property real highlight: 1  // light on its upper edge
            property real shadow: 1
            property int radius: 24     // corners of panels
            property real hue: 0.6      // the colour of the custom glass
            property real strength: 0.35
            property bool bright: false // custom glass is light, with dark text
            property var parts: ({})    // { dock: { opacity: 0.8 } }: one component's own values
        }
    }

    // ---- from what is behind it to a piece of glass
    function lightOn(t: var, was: bool): bool { // dark text on light glass?
        if (mode === "light") return true;
        if (mode === "dark") return false;
        if (mode === "custom") return store.bright;
        return (t?.l ?? 0.1) > (was ? 0.5 : 0.6); // a margin, so it does not flip back and forth
    }
    function inkOn(t: var, was: bool): bool { // the same without glass: whichever can be read better
        if (!t) return false;
        const l = Under.lum(t.mean), dark = (l + 0.05) / 0.058, white = 0.96 / (l + 0.05);
        return was ? dark * 1.3 > white : dark > white * 1.3;
    }
    readonly property var none: Qt.rgba(0, 0, 0, 0)
    function material(part: string, t: var, light: bool): var {
        if (clear(part)) return { fill: none, rim: none, edge: none, sheen: none, shadow: 0, spread: 1 };
        const m = t?.mean ?? Under.plain, l = t?.l ?? 0.12, c = Qt.rgba(m[0], m[1], m[2], 1), chroma = Math.max(m[0], m[1], m[2]) - Math.min(m[0], m[1], m[2]);
        const bar = part === "bar", custom = mode === "custom";
        let h = Math.max(0, c.hslHue), s = Math.min(0.5, c.hslSaturation * 0.8) * Math.min(1, chroma / 0.12) * (mode === "dark" ? 0.6 : 1);
        if (custom) { h = store.hue; s = store.strength; }
        if (mode === "aether") s = 0;
        s = Math.min(0.85, s * knob(part, "tint"));
        const g = Qt.hsla(h, s, light ? (custom ? 0.88 : 0.975 - 0.06 * s) : custom ? 0.15 : mode === "dark" ? 0.045 : 0.075 + 0.05 * l + 0.03 * s, 1);
        // Only as dense as reading on it requires
        const ink = light ? [0.086, 0.086, 0.102] : [0.957, 0.957, 0.961], il = Under.lum(ink);
        const reads = a => Math.min(...[t?.lo ?? m, t?.hi ?? m, m].map(p => { const q = Under.lum([p[0] + (g.r - p[0]) * a, p[1] + (g.g - p[1]) * a, p[2] + (g.b - p[2]) * a]); return (Math.max(il, q) + 0.05) / (Math.min(il, q) + 0.05); }));
        let a = (light ? 0.54 + 0.1 * (1 - l) : mode === "dark" ? 0.68 : 0.46 + 0.14 * l) * (bar ? 0.4 : 1) * knob(part, "opacity");
        a = Math.max(bar ? 0.12 : 0.42, Math.min(0.94, a));
        while (a < 0.92 && reads(a) < (bar ? 4.5 : 7)) a += 0.03;
        const edge = light ? Qt.rgba(0, 0, 0, 1) : Qt.hsla(h, s, 0.9, 1), border = knob(part, "border"), shine = knob(part, "highlight");
        return {
            fill: Qt.alpha(g, a), edge: Qt.alpha(edge, 0.11 * border),
            rim: light ? Qt.rgba(1, 1, 1, Math.min(1, 0.72 * border * (0.4 + 0.6 * shine))) : Qt.alpha(edge, Math.min(0.7, 0.32 * border * (0.4 + 0.6 * shine))),
            sheen: Qt.rgba(1, 1, 1, (light ? 0.22 : 0.045) * shine * (bar ? 0.6 : 1)),
            shadow: Math.min(0.33, (light ? 0.2 : 0.3) * knob(part, "shadow")), spread: Math.max(0.6, knob(part, "shadow"))
        };
    }

    // ---- a full set of colours
    function set_(t: var, light: bool): var {
        const src = Qt.color(palette.accent || "#808080"), grey = !palette.accent && mode !== "custom" || mode === "aether";
        const h = mode === "custom" ? store.hue : Math.max(0, src.hslHue), s = grey ? 0 : mode === "custom" ? Math.max(0.4, store.strength) : src.hslSaturation;
        const glass = material(Under.host ? "panels" : Under.me, t, light), out = { light, glass: glass.fill, border: glass.edge, rim: glass.rim };
        if (light) return Object.assign(out, {
            ink: Qt.color("#16161a"), accent: grey ? Qt.color("#2c2c31") : Qt.hsla(h, Math.min(0.75, Math.max(0.4, s)), 0.36, 1), accentInk: Qt.color("#ffffff"), red: Qt.color("#c5252f")
        });
        return Object.assign(out, {
            ink: Qt.color("#f4f4f5"), accent: grey ? Qt.color("#e2e2e7") : Qt.hsla(h, Math.min(0.78, Math.max(0.36, s)), 0.72, 1), accentInk: Qt.color("#0b0b0d"), red: Qt.color("#ff5f66")
        });
    }
    readonly property var palette: Under.palette
    property bool light: false
    function judge(): void { light = lightOn(Under.mood ?? { l: palette.colours?.length ? Under.plain[1] : 0.1 }, light); }
    onModeChanged: judge()
    onBrightChanged: judge()
    property bool sudden: false
    Connections {
        target: Under
        function onMoodChanged() { root.judge(); }
        function onCut() { root.sudden = true; calm.restart(); }
    }
    Timer { id: calm; interval: 20; onTriggered: root.sudden = false }
    readonly property var goal: set_(Under.mood, light)
    // The same for what surrounds everything, window borders for one: it follows the wallpaper only
    readonly property var still: set_(Under.ground, lightOn(Under.ground, false))

    // ---- what everything uses. Changes blend, so going to another window recolours gently.
    // (One animation for all: a Behavior inside a singleton crashes Qt 6.)
    property var from: null
    property var to: null
    property real blend: 1
    NumberAnimation { id: fade; target: root; property: "blend"; from: 0; to: 1; duration: 480; easing.type: Easing.InOutQuad }
    function mix(key: string): color {
        if (!to) return goal[key];
        const a = from[key], b = to[key], t = blend;
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }
    function recolour(): void {
        const keys = ["glass", "ink", "accent", "accentInk", "border", "rim", "red"];
        if (to && !sudden && keys.every(k => Qt.colorEqual(to[k], goal[k]))) return;
        const now = {}, first = !to || sudden;
        for (const k of keys) now[k] = first ? goal[k] : mix(k);
        from = now; to = goal;
        if (first) { fade.stop(); blend = 1; } else fade.restart();
    }
    onGoalChanged: recolour()
    Component.onCompleted: { judge(); recolour(); }
    readonly property color glass: mix("glass")
    readonly property color text: mix("ink")
    readonly property color wallInk: inkOn(Under.ground, false) ? "#16161a" : "#f4f4f5" // straight on the wallpaper
    readonly property color accent: mix("accent")
    readonly property color accentInk: mix("accentInk")
    readonly property color border: mix("border")
    readonly property color rim: mix("rim")
    readonly property color red: mix("red")
    function ink(a: real): color { return Qt.rgba(text.r, text.g, text.b, a); } // text colour, thinned
    readonly property color surface: ink(0.055)
    readonly property color surfaceHover: ink(0.11)
    readonly property color surfaceActive: ink(0.18)
    readonly property color borderBright: ink(0.22)
    readonly property color textMuted: ink(0.76)
    readonly property color textFaint: ink(0.58)
    readonly property color inverse: light ? "#ffffff" : "#0a0a0b"

    // 4px spacing scale
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s6: 24

    readonly property int radiusSmall: 8
    readonly property int radius: 14
    readonly property int radiusLarge: store.radius

    readonly property string font: "Inter"
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property int textSmall: 11
    readonly property int textBody: 13
    readonly property int textTitle: 16

    // ---- motion: ~/.config/aether-shell/motion.json
    // One place says how everything moves. Every part of the desktop takes its times and distances from here, and
    // Hyprland reads the same file (~/.config/hypr/config/aether-motion.lua). Settings page: Wallpapers, Motion.
    readonly property var looks: ({ // the presets, with everything written out
        cinematic:   { speed: 1,    intensity: 1,   spring: 0.35, windows: "scale", minimise: "dock", workspaces: "depth", dock: "magnify", launcher: "scale", panels: "slide", notices: "slide", menus: "grow", stagger: true,  parallax: true,  shadow: 1,   eco: "battery" },
        fluid:       { speed: 1.15, intensity: 0.8, spring: 0.7,  windows: "scale", minimise: "dock", workspaces: "slide", dock: "magnify", launcher: "scale", panels: "slide", notices: "slide", menus: "grow", stagger: true,  parallax: false, shadow: 1,   eco: "battery" },
        minimal:     { speed: 1.35, intensity: 0.4, spring: 0,    windows: "scale", minimise: "fade", workspaces: "fade",  dock: "magnify", launcher: "fade",  panels: "fade",  notices: "fade",  menus: "fade", stagger: false, parallax: false, shadow: 0.8, eco: "battery" },
        performance: { speed: 1.6,  intensity: 0.5, spring: 0,    windows: "scale", minimise: "fade", workspaces: "slide", dock: "simple",  launcher: "fade",  panels: "slide", notices: "slide", menus: "fade", stagger: false, parallax: false, shadow: 0.6, eco: "always" }
    })
    readonly property var styles: ({ // what each kind can do; "none" is without animation
        windows: ["scale", "rise", "fade", "none"], minimise: ["dock", "fade", "none"], workspaces: ["depth", "slide", "vertical", "fade", "none"], dock: ["magnify", "simple", "none"],
        launcher: ["scale", "rise", "fade", "none"], panels: ["slide", "fade", "none"], notices: ["slide", "fade", "none"], menus: ["grow", "fade", "none"], eco: ["never", "battery", "always"]
    })
    readonly property var dials: ({ speed: [0.5, 2], intensity: [0, 1.5], spring: [0, 1], shadow: [0, 1.5] })
    readonly property alias look: moves.preset
    readonly property alias motionOn: moves.on
    readonly property alias reduced: moves.reduced
    property bool onBattery: false // told by the shell; other programs do nothing heavy
    readonly property bool eco: moves.eco === "always" || moves.eco === "battery" && onBattery
    readonly property bool stagger: moves.on && !moves.reduced && moves.stagger
    readonly property bool parallax: moves.on && !moves.reduced && moves.parallax && !eco
    readonly property real travel: moves.on && !moves.reduced ? moves.intensity : 0 // how far things move, 1 is normal
    readonly property real springy: moves.on && !moves.reduced ? moves.spring : 0
    function pick(name: string): bool {
        if (!looks[name]) return false;
        for (const k in looks[name]) moves[k] = looks[name][k];
        moves.preset = name; keep.restart(); return true;
    }
    function tune(key: string, v: var): bool { // from the settings page or the command line: only what is known gets in
        if (key === "on" || key === "reduced" || key === "stagger" || key === "parallax") { if (typeof v !== "boolean") return false; }
        else if (dials[key]) { if (typeof v !== "number" || !isFinite(v)) return false; v = Math.round(Math.max(dials[key][0], Math.min(dials[key][1], v)) * 100) / 100; }
        else if (!styles[key]?.includes(v)) return false;
        moves[key] = v;
        if (key !== "on" && key !== "reduced") moves.preset = Object.keys(looks).find(n => Object.keys(looks[n]).every(k => looks[n][k] === moves[k])) ?? "custom";
        keep.restart(); return true;
    }
    function dial(key: string): var { return moves[key]; }
    function style(kind: string): string { return !moves.on ? "none" : moves[kind] === "none" ? "none" : moves.reduced ? "fade" : moves[kind]; }
    function away(kind: string, n: real): real { const s = style(kind); return s === "none" || s === "fade" ? 0 : n * travel; } // how far something of this kind starts from its place
    function ms(n: real): int { return moves.on ? Math.max(1, Math.round(n * pace)) : 1; }
    function time(kind: string, n: real): int { return style(kind) === "none" ? 1 : ms(n); } // n milliseconds at normal speed
    Timer { id: keep; interval: 120; onTriggered: motionFile.writeAdapter() }
    FileView {
        id: motionFile
        path: root.home + "motion.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: if (!keep.running) reload()
        JsonAdapter { // the same as "cinematic"
            id: moves
            property bool on: true
            property bool reduced: false
            property string preset: "cinematic"
            property real speed: 1        // 2 is twice as fast
            property real intensity: 1    // how far and how much
            property real spring: 0.35    // 0 settles without any give
            property string windows: "scale"
            property string minimise: "dock"
            property string workspaces: "depth"
            property string dock: "magnify"
            property string launcher: "scale"
            property string panels: "slide"
            property string notices: "slide"
            property string menus: "grow"
            property bool stagger: true
            property bool parallax: true
            property real shadow: 1
            property string eco: "battery"
        }
    }
    readonly property string motionText: motionFile.text() // for the shell, which hands changes on to Hyprland
    readonly property real pace: (moves.reduced ? 0.6 : 1) / Math.max(0.5, Math.min(2, moves.speed))
    readonly property int fast: ms(120)    // colour, hover, press
    readonly property int normal: ms(220)  // small parts, menus
    readonly property int slow: ms(340)    // panels
    readonly property list<real> easeOut: [0.23, 1, 0.32, 1, 1, 1]   // arrives softly
    readonly property list<real> easeIn: [0.4, 0, 0.8, 0.4, 1, 1]    // leaves without waiting
    readonly property list<real> easeMove: [0.3, 0, 0.1, 1, 1, 1]    // from one place to another
    readonly property list<real> give: [0.3, 1 + 0.28 * springy, 0.4, 1, 1, 1] // arrives with a little give, as much as chosen
}
