pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Everything the service says. Values that the hardware does not give are null and are shown as "–".
Singleton {
    id: root
    property var live: null
    property bool on: false
    property string note: ""
    property var keys: []
    property var fine: []
    property var coarse: []
    property var longer: []
    property int rev: 0
    property real lastTick: 0
    readonly property var none: ({})
    readonly property var cpu: live?.cpu ?? none
    readonly property var nv: live?.nv ?? none
    readonly property var amd: live?.amd ?? none
    readonly property var mem: live?.mem ?? none
    readonly property var disk: live?.disk ?? none
    readonly property var net: live?.net ?? none
    readonly property var bat: live?.bat ?? none
    readonly property var slow: live?.slow ?? none
    readonly property var caps: live?.caps ?? none
    readonly property var conf: live?.conf ?? none
    readonly property var profile: live?.profile ?? none
    readonly property var play: live?.play ?? null
    readonly property var rec: live?.rec ?? null
    readonly property var busy: live?.busy ?? null
    readonly property var fans: live?.fans ?? []
    readonly property var alerts: live?.alerts ?? []
    readonly property int window: conf.window ?? 300
    readonly property bool compact: conf.compact ?? false
    readonly property bool detailed: conf.detailed ?? false
    readonly property var profiles: [["extreme", "Extreme Battery", "battery_android_alert", "Everything given up that costs power"], ["silent", "Silent", "nightlight", "Low power, screen as it is"], ["saver", "Battery Saver", "battery_saver", "Low power, 60 Hz, dimmer screen"], ["balanced", "Balanced", "balance", "Power when it is needed"], ["performance", "Performance", "bolt", "Everything the firmware allows"], ["gaming", "Gaming", "sports_esports", "Full power and the screen's highest rate"], ...(conf.custom ?? []).map(c => [c.id, c.name, "tune", "Your own"])]
    function named(id: string): string { return profiles.find(p => p[0] === id)?.[1] ?? "–"; }
    function send(o: var): void { sock.write(JSON.stringify(o) + "\n"); sock.flush(); }
    function set(k: string, v: var): void { if (live) live = Object.assign({}, live, { conf: Object.assign({}, conf, { [k]: v }) }); held[k] = [v, Date.now()]; send({ do: "set", key: k, value: v }); }
    property var held: ({}) // just changed here, so an older message must not put it back for a moment
    function say(t: string): void { note = t; quiet.restart(); }
    Timer { id: quiet; interval: 5000; onTriggered: root.note = "" }

    // Questions with an answer: ask({ do: "units", scope: "user" }, (data, error) => ...)
    property int rid: 0
    property var waiting: ({})
    function ask(o: var, then: var, hush: var): void { rid++; waiting[rid] = [then ?? null, !!hush]; send(Object.assign({ rid }, o)); }
    signal event(var m) // diag, bench, changed
    property var procs: ({ rows: [], users: ({}) })
    property int procRev: 0
    // Topics are only sent while a page that needs them is open
    property var wanted: ({})
    function need(topic: string, yes: bool): void { const n = Object.assign({}, wanted); n[topic] = Math.max(0, (n[topic] ?? 0) + (yes ? 1 : -1)); wanted = n; subs.restart(); }
    Timer { id: subs; interval: 30; onTriggered: root.send({ do: "sub", topics: Object.keys(root.wanted).filter(t => root.wanted[t] > 0) }) }
    // A question to the person: confirm({ title, text, yes, danger }, () => ...)
    property var question: null
    function confirm(q: var, then: var): void { question = Object.assign({ then }, q); }

    // Values of one line in the last `secs` seconds: [[time, value], ...]
    function series(key: string, secs: int): var {
        const i = keys.indexOf(key) + 1; if (!i) return [];
        const from = (live?.t ?? 0) - secs; if (secs <= 300) { let a = fine.length; while (a > 0 && fine[a - 1][0] >= from - 12) a--; const o = []; for (; a < fine.length; a++) o.push([fine[a][0], fine[a][i]]); return o; }
        const f = fine[0]?.[0] ?? 0, c = coarse[0]?.[0] ?? f;
        const near = [...coarse.filter(r => r[0] < f), ...fine.filter((r, n) => n % 5 === 0 || n === fine.length - 1)];
        const rows = secs <= 3600 ? near : [...longer.filter(r => r[0] < c), ...near.filter((r, n) => n % 6 === 0 || n === near.length - 1)];
        const out = []; for (const r of rows) if (r[0] >= from - 12) out.push([r[0], r[i]]); return out;
    }
    function stat(key: string, secs: int): var { let lo = Infinity, hi = -Infinity, s = 0, n = 0; for (const p of series(key, secs)) if (p[1] !== null) { lo = Math.min(lo, p[1]); hi = Math.max(hi, p[1]); s += p[1]; n++; } return n ? { min: lo, max: hi, avg: s / n } : null; }
    onWindowChanged: if (window > 3600) fetchLong()
    function fetchLong(): void { ask({ do: "long" }, d => { if (d) { longer = d; rev++; } }); }

    // One slow clock for everything that moves. It stands still when nobody looks, on battery, or when motion is off,
    // and ticks less often while you work in another window.
    property bool shown: true
    property bool front: true
    readonly property real motion: conf.motion ?? 1
    property bool calm: false // the overlay has nothing that glides
    readonly property bool moving: !calm && shown && on && motion > 0 && (conf.smooth ?? true) && (bat.plugged ?? true)
    // The scene also moves on battery, at a slower pace
    readonly property bool alive: !calm && shown && on && motion > 0 && (conf.smooth ?? true)
    property real clock: 0
    property real phase: 1 // from one reading to the next
    property real was: 0
    // The beams run while the chips work, not over an idle desktop
    readonly property bool working: (cpu.util ?? 0) > 15 || (nv.util ?? 0) > 10 || busy !== null
    readonly property bool beam: moving && working && (conf.scan ?? true)
    property int spin: 0 // how many things turn at the moment
    readonly property int glide: window <= 60 ? 100 : 250 // a graph of five minutes moves less than two pixels a second
    function tick(): void { const n = Date.now(); clock += Math.min(0.25, (n - was) / 1000); was = n; if (n - stepped >= glide - 10) { stepped = n; phase = Math.min(1, (n - lastTick) / 1000); } }
    property real stepped: 0
    Timer { running: root.moving && (root.spin > 0 || root.window <= 300); repeat: true; interval: root.spin < 1 ? root.glide : !root.front ? 200 : root.motion > 1.4 ? 16 : root.motion < 0.6 ? 100 : 50; onTriggered: root.tick() }
    onMovingChanged: { was = Date.now(); if (!moving) phase = 1; }
    onShownChanged: if (on) send({ do: "hidden", on: !shown })

    Socket {
        id: sock
        path: (Quickshell.env("AETHER_OMEN_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-omen.sock"
        connected: true
        onConnectedChanged: { root.on = connected; root.waiting = ({}); if (connected) { root.send({ do: "watch" }); subs.restart(); if (root.window > 3600) root.fetchLong(); } else again.restart(); }
        onError: again.restart()
        parser: SplitParser {
            onRead: line => {
                let m; try { m = JSON.parse(line); } catch (e) { return; }
                if (m.type === "live") {
                    const last = root.fine.length ? root.fine[root.fine.length - 1][0] : 0;
                    if (m.t > last) { const add = (l, r, keep) => { const n = l.findIndex(x => x[0] > m.t - keep); return n < 0 ? [r] : [...(n ? l.slice(n) : l), r]; }; root.fine = add(root.fine, m.fine, 305); if (m.coarse) root.coarse = add(root.coarse, m.coarse, 3610); if (m.long) root.longer = add(root.longer, m.long, 86460); }
                    for (const k in root.held) if (Date.now() - root.held[k][1] < 1500) m.conf[k] = root.held[k][0]; else delete root.held[k];
                    if (m.profile.trouble) root.say(m.profile.trouble);
                    root.lastTick = Date.now(); root.phase = root.moving && root.window <= 300 ? 0 : 1; root.live = m; root.on = true; root.rev++;
                }
                else if (m.type === "procs") { root.procs = m; root.procRev++; }
                else if (m.type === "reply") { const f = root.waiting[m.rid]; delete root.waiting[m.rid]; if (m.error && !f?.[1]) root.say(m.error); if (f?.[0]) f[0](m.data ?? null, m.error ?? ""); }
                else if (m.type === "history") { root.keys = m.keys; root.fine = m.fine; root.coarse = m.coarse; root.rev++; }
                else if (m.type === "error") root.say("Not possible: " + m.error);
                else root.event(m);
            }
        }
    }
    Timer { id: again; interval: 1500; onTriggered: { sock.connected = false; sock.connected = true; } }
}
