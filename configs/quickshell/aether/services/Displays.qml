pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Resolution and refresh rate. A change goes back by itself unless it is confirmed, so a picture you
// cannot see never stays. What you keep is written to displays.lua and read by hypr/config/aether-display.lua.
Singleton {
    id: root
    property var list: []       // [{ name, model, now: "1920x1080@165", size, rate, sizes: [{ size, rates }] }]
    property var trial: null    // { name, before, left }
    property string note: ""
    property var kept: ({})
    readonly property string home: Quickshell.env("HOME") + "/.config/aether-shell/"
    function refresh(): void { if (!read.running) read.running = true; }
    function named(name: string): var { return list.find(m => m.name === name) ?? null; }
    function fit(name: string, size: string): void { const m = named(name), r = m?.sizes.find(s => s.size === size)?.rates; if (r) use(name, size, r.includes(m.rate) ? m.rate : r[0]); }
    function use(name: string, size: string, rate: string): void {
        const m = named(name); if (!m || write.running || !m.sizes.some(s => s.size === size && s.rates.includes(rate)) || m.size === size && m.rate === rate) return;
        note = ""; trial = { name, before: trial?.name === name ? trial.before : [m.size, m.rate], now: [size, rate], left: 12 };
        put(name, size, rate);
    }
    function put(name: string, size: string, rate: string): void {
        const m = named(name); if (!m || !/^[\w-]+$/.test(name)) return;
        write.command = ["hyprctl", "eval", `hl.monitor({ output = "${name}", mode = "${size}@${rate}", position = "${m.x}x${m.y}", scale = "${m.scale}" })`]; write.running = true;
    }
    function keepIt(): void { if (!trial) return; kept = Object.assign({}, kept, { [trial.name]: trial.now.join("@") }); trial = null; save(); }
    function back(): void { if (!trial) return; const t = trial; trial = null; if (write.running) { waiting = t; return; } put(t.name, t.before[0], t.before[1]); }
    property var waiting: null
    function save(): void { file.setText("-- Written by the Control Center: the display modes you kept. Delete this file to go back to monitors.lua.\nreturn {\n" + Object.keys(kept).filter(k => /^[\w-]+$/.test(k)).map(k => `    ["${k}"] = "${kept[k]}",\n`).join("") + "}\n"); }
    Timer { running: root.trial !== null; interval: 1000; repeat: true; onTriggered: { const t = root.trial; if (t.left <= 1) root.back(); else root.trial = Object.assign({}, t, { left: t.left - 1 }); } }
    Process {
        id: read
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector { onStreamFinished: { try {
            root.list = JSON.parse(text).map(m => {
                const by = {}; for (const s of m.availableModes ?? []) { const p = s.match(/^(\d+x\d+)@([\d.]+)Hz$/); if (p) { const r = String(Math.round(p[2])); if (!by[p[1]]) by[p[1]] = []; if (!by[p[1]].includes(r)) by[p[1]].push(r); } }
                const size = m.width + "x" + m.height, rate = String(Math.round(m.refreshRate)); if (!by[size]) by[size] = []; if (!by[size].includes(rate)) by[size].push(rate);
                const area = s => s.split("x").reduce((a, b) => a * b, 1);
                return { name: m.name, model: m.name.startsWith("eDP") ? "Built-in display" : m.model || m.name, size, rate, x: m.x, y: m.y, scale: m.scale, sizes: Object.keys(by).sort((a, b) => area(b) - area(a)).map(s => ({ size: s, rates: by[s].sort((a, b) => b - a) })) };
            });
        } catch (e) { root.note = "Hyprland did not answer"; } } }
    }
    Process {
        id: write
        stdout: StdioCollector { id: said }
        onExited: code => { if (code || !/^ok/.test(said.text.trim())) { root.note = "The display refused this mode"; root.trial = null; } if (root.waiting) { const t = root.waiting; root.waiting = null; root.put(t.name, t.before[0], t.before[1]); } soon.restart(); }
    }
    Timer { id: soon; interval: 500; onTriggered: root.refresh() }
    Connections { target: Hyprland; function onRawEvent(e) { if (/^(monitoradded|monitorremoved|configreloaded)$/.test(e.name)) soon.restart(); } }
    FileView { id: file; path: root.home + "displays.lua"; blockLoading: true; atomicWrites: true; printErrors: false }
    Component.onCompleted: { const k = {}; const re = /\["([\w-]+)"\] = "(\d+x\d+@[\d.]+)"/g; let m; while ((m = re.exec(file.text())) !== null) k[m[1]] = m[2]; kept = k; refresh(); }
}
