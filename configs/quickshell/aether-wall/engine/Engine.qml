pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower

// Decides which wallpaper belongs on each monitor and workspace.
Singleton {
    id: root
    signal refresh(string reason) // surfaces ask again what to show: config, change, tick
    property var preview: ({})    // monitor -> path, while trying a wallpaper out
    property var showing: ({})    // monitor -> { path, key, ws }, reported by the surfaces
    property var positions: ({})  // where each video was, so workspaces resume it
    property var overrides: ({})  // Next/Random inside a schedule, until its next slot
    property bool paused: false   // manual pause
    property var maxed: []        // workspaces with a maximised window; aether-snap.lua says so
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void { if (event.name === "custom" && event.data.startsWith("aether-snap max ")) root.maxed = event.data.slice(14).split(","); }
    }
    Component.onCompleted: Hyprland.dispatch("function() if AetherSnap then AetherSnap.report() end end")
    property bool locked: false
    property int minute: new Date().getHours() * 60 + new Date().getMinutes()
    readonly property bool resting: paused || locked || (Config.c.performance.battery && UPower.onBattery)
    readonly property string monitor: Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
    readonly property string workspace: wsKey(Hyprland.focusedMonitor?.activeWorkspace)
    readonly property var kinds: ({ image: "Still", video: "Video", shader: "Live" })

    function wsKey(ws: var): string { return !ws ? "1" : ws.id > 0 ? String(ws.id) : ws.name.replace(/:/g, "_"); }

    // ---- what is assigned where. Most specific first; a display outranks a workspace.
    function matchKey(mon: string, ws: string): string {
        const c = Config.c, keys = [];
        if (c.perMonitor && c.perWorkspace) keys.push(`${mon}:${ws}`);
        if (c.perMonitor) keys.push(`${mon}:*`);
        if (c.perWorkspace) keys.push(`*:${ws}`);
        return keys.find(k => c.assign[k]) ?? "*:*";
    }
    function sourceFor(mon: string, ws: string): var { return Config.c.assign[matchKey(mon, ws)] ?? null; }
    function find(list: string, id: string): var { return Config.c[list].find(x => x.id === id) ?? null; }
    function slotIndex(sched: var, date: var): int {
        const now = date.getHours() * 60 + date.getMinutes();
        let best = -1, bestAt = -1, last = -1, lastAt = -1;
        sched.slots.forEach((s, i) => {
            const at = Sun.parse(s.at, date);
            if (at < 0 || !s.source) return;
            if (at <= now && at > bestAt) { best = i; bestAt = at; }
            if (at > lastAt) { last = i; lastAt = at; }
        });
        return best >= 0 ? best : last; // before the first slot, last night's still applies
    }
    // Follows a schedule to the source it currently points at
    function flatten(src: var): var {
        if (src?.type !== "schedule") return { src, tag: "" };
        const s = find("schedules", src.id), i = s ? slotIndex(s, new Date()) : -1;
        return i < 0 ? { src: null, tag: "" } : { src: s.slots[i].source, tag: `${src.id}@${i}` };
    }
    function showOf(src: var): var {
        const d = Config.c.slideshow;
        if (src?.type === "collection") return { id: "c-" + src.id, name: "", from: { kind: "collection", value: src.id }, minutes: d.minutes, order: d.order, exclude: [] };
        return src?.type === "slideshow" ? find("slideshows", src.id) : null;
    }
    function itemsOf(show: var): var {
        const v = show.from.value, skip = new Set([...Config.c.excluded, ...(show.exclude ?? [])]), has = p => Library.byPath[p] && Library.byPath[p].kind !== "broken";
        let list;
        switch (show.from.kind) {
        case "favourites": list = Config.c.favourites.filter(has); break;
        case "collection": list = (find("collections", v)?.items ?? []).filter(has); break;
        case "category": list = Library.items.filter(i => i.category === v).map(i => i.path); break;
        case "kind": list = Library.items.filter(i => v === "live" ? i.kind !== "image" : i.kind === v).map(i => i.path); break;
        default: list = Library.items.map(i => i.path);
        }
        return list.filter(p => !skip.has(p));
    }
    function describe(src: var): string {
        if (!src) return "Not set";
        if (src.type === "wallpaper") return Library.byPath[src.id]?.name ?? "Missing file";
        return find(src.type + "s", src.id)?.name ?? "Deleted";
    }
    // A picture that stands for a source, for the manager
    function cover(src: var): var {
        const f = flatten(src).src;
        if (!f) return null;
        if (f.type === "wallpaper") return Library.byPath[f.id] ?? null;
        const s = showOf(f); return s ? Library.byPath[itemsOf(s)[0]] ?? null : null;
    }

    // ---- slideshows. Each place a slideshow is used keeps its own position and history.
    function slideKey(mon: string, ws: string, src: var): string { return `${Config.c.perMonitor ? mon : "*"}|${matchKey(mon, ws)}|${src.type}:${src.id}`; }
    function place(key: string): var { const all = Config.state.slides; if (!all[key]) all[key] = { hist: [], pos: -1, bag: [], since: 0 }; return all[key]; }
    function shuffle(a: var): var { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }
    function step(st: var, items: var, order: string, dir: int): void {
        const cur = st.hist[st.pos];
        if (order === "sequential") {
            const i = items.indexOf(cur);
            st.hist = [items[i < 0 ? 0 : (i + dir + items.length) % items.length]]; st.pos = 0;
        } else if (dir < 0) { if (st.pos > 0) st.pos--; }
        else if (st.pos < st.hist.length - 1) st.pos++;
        else {
            // Draw without repeats until everything has been shown once
            st.bag = (st.bag ?? []).filter(p => items.includes(p) && p !== cur);
            if (!st.bag.length) st.bag = shuffle(items.filter(p => p !== cur));
            st.hist = [...st.hist, st.bag.shift() ?? items[0]].slice(-60); st.pos = st.hist.length - 1;
        }
        st.since = Date.now(); Config.touchState();
    }
    function slide(key: string, show: var, entering: bool, held: bool): string {
        const items = itemsOf(show);
        if (!items.length) return "";
        const st = place(key);
        const cur = st.hist[st.pos], due = Date.now() - st.since >= show.minutes * 60000, paused = Config.c.slideshow.paused;
        if (!cur || !items.includes(cur)) { st.hist = st.hist.filter(p => items.includes(p)); st.pos = st.hist.length - 1; step(st, items, show.order, 1); note(st.hist[st.pos]); }
        else if (!paused && !held && items.length > 1 && (due || (entering && Config.c.automation.onWorkspace))) { step(st, items, show.order, 1); note(st.hist[st.pos]); }
        return st.hist[st.pos];
    }

    // The wallpaper for a monitor and workspace right now. "peek" never advances anything.
    function pick(mon: string, ws: string, entering: bool, held: bool): string {
        if (preview[mon]) return preview[mon];
        const key = matchKey(mon, ws), f = flatten(sourceFor(mon, ws));
        if (f.src) {
            if (f.tag && overrides[f.tag]) return overrides[f.tag];
            if (f.src.type === "wallpaper") { if (Library.byPath[f.src.id]) return f.src.id; }
            else { const s = showOf(f.src), p = s ? slide(slideKey(mon, ws, f.src), s, entering, held) : ""; if (p) return p; }
        }
        // Deleted file or empty collection: use the default, then anything at all
        const d = Config.c.assign["*:*"];
        if (key !== "*:*" && d?.type === "wallpaper" && Library.byPath[d.id]) return d.id;
        return Library.items.find(i => i.kind === "image")?.path ?? "";
    }
    function peek(mon: string, ws: string): string {
        const f = flatten(sourceFor(mon, ws));
        if (f.src?.type === "wallpaper") return f.src.id;
        if (!f.src) return "";
        const st = Config.state.slides[slideKey(mon, ws, f.src)]; return st ? st.hist[st.pos] ?? "" : "";
    }
    function options(path: string, mon: string): var {
        const w = Config.c.wallpapers;
        return Object.assign({ fit: "fill", zoom: 1, x: 0.5, y: 0.5, volume: 0, speed: 1, smooth: false }, w[path], Config.c.perMonitor ? w[`${mon}|${path}`] : null);
    }
    function setOption(path: string, mon: string, name: string, value: var): void {
        const key = mon ? `${mon}|${path}` : path;
        Config.edit(c => { c.wallpapers[key] = Object.assign({}, c.wallpapers[key], { [name]: value }); });
    }
    function clearOptions(path: string): void { Config.edit(c => { for (const k of Object.keys(c.wallpapers)) if (k === path || k.endsWith("|" + path)) delete c.wallpapers[k]; }); }

    function transitionFor(ws: string): string {
        const t = Config.c.transition; let k = t.perWorkspace[ws] ?? t.type;
        if (k === "random") { const pool = t.pool.length ? t.pool : ["crossfade"]; k = pool[Math.floor(Math.random() * pool.length)]; }
        return k;
    }

    // ---- actions
    function note(path: string): void {
        if (!path) return;
        Config.state.recent = [path, ...Config.state.recent.filter(p => p !== path)].slice(0, 60);
        Config.stateChanged(); Config.touchState();
    }
    // Sets one place. Choosing a workspace on every display also covers displays with
    // their own wallpaper, so the change is always visible.
    function put(c: var, key: string, src: var): void {
        const ws = key.slice(key.lastIndexOf(":") + 1), a = c.assign;
        if (key.startsWith("*:") && ws !== "*") {
            for (const k of Object.keys(a)) if (k !== key && k.endsWith(":" + ws)) delete a[k];
            if (src) for (const k of Object.keys(a)) if (k !== "*:*" && k.endsWith(":*")) a[k.slice(0, -1) + ws] = src;
        }
        if (src) a[key] = src; else delete a[key];
    }
    function assign(keys: var, src: var): void {
        Config.edit(c => { for (const k of keys) put(c, k, src); });
        if (src?.type === "wallpaper") note(src.id);
    }
    function targetKey(mon: string, ws: string): string { return Config.c.perWorkspace ? `*:${ws}` : Config.c.perMonitor && Quickshell.screens.length > 1 ? `${mon}:*` : "*:*"; }
    // Next, previous or random for the focused monitor's workspace
    function move(dir: int, random: bool): void {
        const mon = monitor, ws = workspace, f = flatten(sourceFor(mon, ws)), show = showOf(f.src), items = show ? itemsOf(show) : [];
        if (items.length > 1) {
            const st = place(slideKey(mon, ws, f.src));
            if (random) st.pos = st.hist.length - 1;
            step(st, items, random ? "shuffle" : show.order, dir); note(st.hist[st.pos]);
            return root.refresh("change");
        }
        const all = Library.items.map(i => i.path).filter(p => !Config.c.excluded.includes(p)), cur = showing[mon]?.path ?? "", i = all.indexOf(cur);
        if (all.length < 2) return;
        const path = random ? shuffle(all.filter(p => p !== cur))[0] : all[(i + dir + all.length) % all.length];
        if (f.tag) { overrides[f.tag] = path; note(path); root.refresh("change"); }
        else assign([matchKey(mon, ws) === `${mon}:${ws}` ? `${mon}:${ws}` : targetKey(mon, ws)], { type: "wallpaper", id: path });
    }
    function toggle(list: string, path: string): void { Config.edit(c => { c[list] = c[list].includes(path) ? c[list].filter(p => p !== path) : [...c[list], path]; }); }
    function toggleLive(): void { Config.edit(c => { c.live = !c.live; }); }
    function toggleShows(): void { Config.edit(c => { c.slideshow.paused = !c.slideshow.paused; }); }
    function setPreview(mon: string, path: string): void { const p = Object.assign({}, preview); if (path) p[mon] = path; else delete p[mon]; preview = p; refresh("change"); }
    function report(mon: string, info: var): void { const s = Object.assign({}, showing); if (info && Quickshell.screens.some(x => x.name === mon)) s[mon] = info; else delete s[mon]; showing = s; }
    function uid(): string { return Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36); }

    // ---- sharing collections. Paths inside the wallpaper folder are stored relative to it,
    // so the file works on another computer that has the same wallpapers.
    FileView { id: disk; blockLoading: true; blockWrites: true; printErrors: false; preload: false }
    function exportCollections(path: string): string {
        const short_ = p => p.startsWith(Config.root_ + "/") ? p.slice(Config.root_.length + 1) : p;
        disk.path = path;
        disk.setText(JSON.stringify({ aetherWallCollections: 1, collections: Config.c.collections.map(k => ({ name: k.name, fav: k.fav, items: k.items.map(short_) })) }, null, 2) + "\n");
        return "Collections exported";
    }
    function importCollections(path: string): string {
        let list;
        try { disk.path = ""; disk.path = path; const d = JSON.parse(disk.text()); if (!d.aetherWallCollections && !d.monoWallCollections) throw 0; list = d.collections.map(k => ({ name: String(k.name), fav: !!k.fav, items: k.items.map(p => p.startsWith("/") ? p : Config.root_ + "/" + p) })); }
        catch (e) { return "That is not a collections file"; }
        const missing = new Set(list.reduce((a, k) => a.concat(k.items), []).filter(p => !Library.byPath[p])).size;
        Config.edit(c => { for (const k of list) { const same = c.collections.find(x => x.name === k.name); if (same) same.items = [...new Set([...same.items, ...k.items])]; else c.collections.push(Object.assign({ id: uid() }, k)); } });
        return `Imported ${list.length} collections` + (missing ? `, ${missing} files are not on this computer` : "");
    }

    // ---- timekeeping: wakes when the next slideshow is due, at most a minute apart
    function tick(): void { minute = new Date().getHours() * 60 + new Date().getMinutes(); refresh("tick"); schedule(); }
    function schedule(): void {
        let wait = 60000 - Date.now() % 60000 + 50;
        if (!Config.c.slideshow.paused) for (const m in showing) {
            const f = flatten(sourceFor(m, showing[m].ws)), s = showOf(f.src), st = s ? Config.state.slides[slideKey(m, showing[m].ws, f.src)] : null;
            if (st) wait = Math.min(wait, Math.max(1000, st.since + s.minutes * 60000 - Date.now()));
        }
        clock.interval = wait; clock.restart();
    }
    Timer { id: clock; interval: 1000; running: true; onTriggered: root.tick() }
    onShowingChanged: Qt.callLater(schedule)
    property string lastSlots: ""
    onMinuteChanged: { // a new schedule slot ends any manual change made in the old one
        const now = Config.c.schedules.map(s => `${s.id}@${slotIndex(s, new Date())}`), keep = {};
        for (const k in overrides) if (now.includes(k)) keep[k] = overrides[k];
        overrides = keep;
    }
    Connections { target: Config; function onCChanged() { root.refresh("config"); Qt.callLater(root.schedule); } }
    Connections { target: Quickshell; function onScreensChanged() { for (const m in root.showing) if (!Quickshell.screens.some(x => x.name === m)) root.report(m, null); } }
    Connections { target: Library; function onItemsChanged() { root.refresh("config"); } function onProxiesChanged() { root.refresh("config"); } }

    // A display seen for the first time gets the "new display" wallpaper, if that is on
    function greet(name: string): void {
        const st = Config.state, a = Config.c.automation.connect, first = !st.monitors[name];
        if (first) { st.monitors[name] = Date.now(); Config.stateChanged(); Config.touchState(); }
        if (first && a.enabled && a.source && !Config.c.assign[`${name}:*`]) assign([`${name}:*`], a.source);
    }
    function start(): void {
        if (!Config.c.automation.randomOnStart) return;
        const ws = workspace, f = flatten(sourceFor(monitor, ws));
        if (f.src) move(1, true);
    }

    // Lock state: one small request on Hyprland's own socket, only while something moves
    readonly property bool animated: Object.values(showing).some(s => { const i = Library.byPath[s.path]; return i && i.kind !== "image"; }) && Config.c.live
    onAnimatedChanged: if (!animated) locked = false
    Timer { interval: root.locked ? 1000 : 3000; repeat: true; running: root.animated; onTriggered: { ask.connected = false; ask.connected = true; } }
    Socket {
        id: ask
        path: Hyprland.requestSocketPath
        onConnectedChanged: if (connected) { write("j/locked"); flush(); }
        parser: SplitParser { onRead: line => { const m = line.match(/"locked":\s*(true|false)/); if (m) root.locked = m[1] === "true"; } }
    }

    // ---- the wallpaper's colours, for the desktop theme and (if turned on) the terminal
    readonly property string accentSource: showing[monitor]?.path ?? ""
    readonly property var themeOn: Config.c.theme
    function vivid(hex: string): string { // keep the hue, make it readable on dark glass
        if (!hex) return "#d9d9de";
        const c = Qt.color(hex); return Qt.hsla(c.hslHue, Math.min(0.85, Math.max(0.35, c.hslSaturation)), Math.min(0.78, Math.max(0.66, c.hslLightness)), 1).toString();
    }
    function paint(): void {
        const t = Config.c.theme, a = vivid(Library.byPath[accentSource]?.accent ?? "");
        const it = Library.byPath[accentSource];
        if (it) { // the shell's Theme.qml turns this into the look of the desktop
            const next = JSON.stringify({ colours: it.colours ?? [], accent: it.accent ?? "" }) + "\n";
            if (next !== palette.last) { palette.last = next; palette.setText(next); }
        }
        const soft = Qt.darker(a, 1.9).toString();
        const term = "# Written by the wallpaper manager (Settings, Colours). Empty while that is off.\n" + (t.terminal ? `cursor ${a}\nurl_color ${a}\nselection_background ${soft}\ncolor4 ${a}\ncolor12 ${Qt.lighter(a, 1.15)}\nactive_tab_background ${a}\nactive_tab_foreground #0a0a0b\nactive_border_color ${a}\n` : "");
        if (term !== kitty.last) { kitty.last = term; kitty.setText(term); reloadKitty.restart(); }
    }
    onAccentSourceChanged: painter.restart()
    onThemeOnChanged: painter.restart()
    Connections { target: Library; function onItemsChanged() { painter.restart(); } }
    Timer { id: painter; interval: 300; onTriggered: root.paint() }
    FileView { id: palette; property string last: text(); path: Config.home + "/.config/aether-shell/palette.json"; blockLoading: true; printErrors: false; atomicWrites: true }
    FileView { id: kitty; property string last: text(); path: Config.home + "/.config/kitty/wallpaper.conf"; blockLoading: true; printErrors: false; atomicWrites: true }
    property var tones: ({}) // display -> small colour map of its wallpaper, used by the glass (components/Under.qml)
    function tell(monitor: string, map: var): void { if (JSON.stringify(tones[monitor]) === JSON.stringify(map)) return; const n = Object.assign({}, tones); n[monitor] = map; tones = n; tonesFile.setText(JSON.stringify(n)); }
    FileView { id: tonesFile; path: (Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-wall-tones.json"; atomicWrites: true; printErrors: false }
    Timer { id: reloadKitty; interval: 200; onTriggered: Quickshell.execDetached(["pkill", "-USR1", "-x", "kitty"]) }
}
