import QtQuick
import qs.core
import qs.ui
import qs.components
// Every process. "N/A" means that Linux does not tell a normal user, or that the reading does not exist for it; it is never guessed.
Item {
    id: root
    property string kind: "all"
    property string view: "list" // list, tree, groups
    property string sort: "cpu"
    property bool down: true
    property var picked: null
    property var open: ({}) // opened branches
    property var smooth: ({}) // pid -> mean load of about the last 20 seconds
    property var all: []
    property var byId: ({})
    readonly property bool wide: width > 980
    Component.onCompleted: { D.need("procs", true); if (Nav.focus) { find.text = Nav.focus; } }
    Component.onDestruction: D.need("procs", false)
    function take(): void {
        const c = D.procs.cols ?? [], out = [], ids = {}, mean = {}; const at = {}; c.forEach((k, i) => at[k] = i);
        for (const r of D.procs.rows) { const o = { id: r[0], pid: r[0], ppid: r[1], name: r[2], uid: r[3], user: D.procs.users[r[3]] ?? String(r[3]), state: r[4], nice: r[5], threads: r[6], start: r[7], cpu: r[8], mem: r[9], nv: r[10], nvMem: r[11], amd: r[12], amdMem: r[13], read: r[14], write: r[15], down: r[16], up: r[17], kind: r[18], app: r[19], grow: r[20], guard: r[21], io: r[14] === null ? null : r[14] + r[15], net: r[16] === null ? null : r[16] + r[17], vram: r[11] === null && r[13] === null ? null : (r[11] ?? 0) + (r[13] ?? 0) }; const was = smooth[o.pid]; mean[o.pid] = was === undefined ? o.cpu : was * 0.85 + o.cpu * 0.15; o.mean = mean[o.pid]; out.push(o); ids[o.pid] = o; }
        smooth = mean; all = out; byId = ids;
    }
    Connections { target: D; function onProcRevChanged() { root.take(); if (root.picked !== null && root.view !== "groups" && root.wide) root.look(); } }
    function heavy(p: var): bool { return p.mean > 5 || p.mem > 1e9 || (p.nv ?? 0) > 10 || (p.amd ?? 0) > 15 || (p.io ?? 0) > 1e7 || (p.net ?? 0) > 1e6 || p.grow > 0; }
    readonly property var sum: { const s = k => all.reduce((a, p) => a + (p[k] ?? 0), 0); const top = (k, min) => all.reduce((b, p) => (p[k] ?? 0) > (b?.[k] ?? min) ? p : b, null); return { cpu: top("mean", 1), mem: top("mem", 0), nv: top("nv", 0), amd: top("amd", 1), io: top("io", 1e5), net: top("net", 1e4), grow: top("grow", 0), n: all.length, threads: s("threads") }; }
    readonly property var rows: {
        const q = find.text.toLowerCase().trim(); const fit = p => (kind === "all" ? p.kind !== "kernel" : kind === "heavy" ? heavy(p) : kind === "system" ? p.kind === "system" || p.kind === "kernel" : p.kind === kind) && (!q || p.name.toLowerCase().includes(q) || String(p.pid) === q || p.user === q || p.app.toLowerCase().includes(q));
        const cmp = (a, b) => { const k = sort === "share" ? "mem" : sort, x = a[k], y = b[k]; if (x === null || x === undefined) return y === null || y === undefined ? 0 : 1; if (y === null || y === undefined) return -1; const d = typeof x === "string" ? x.localeCompare(y) : y - x; return (down ? d : -d) || a.pid - b.pid; }; const list = all.filter(fit);
        if (view === "groups") { const g = {}; for (const p of list) { const k = p.name; if (!g[k]) g[k] = Object.assign({}, p, { id: "g" + k, count: 0, threads: 0, cpu: 0, mean: 0, mem: 0, read: null, write: null, io: null, net: null, nv: null, amd: null, vram: null, group: true }); const e = g[k]; e.count++; for (const f of ["threads", "cpu", "mean", "mem", "read", "write", "io", "net", "nv", "amd", "vram"]) if (p[f] !== null) e[f] = (e[f] ?? 0) + p[f]; } const o = []; for (const e of Object.values(g).sort(cmp)) { o.push(e); if (open[e.id]) for (const p of list.filter(p => p.name === e.name).sort(cmp)) o.push(Object.assign({}, p, { deep: 1 })); } return o; }
        if (view === "tree") { const kids = {}, here = new Set(list.map(p => p.pid)); if (q || kind !== "all") for (const p of list) { let u = byId[p.ppid]; while (u && !here.has(u.pid)) { here.add(u.pid); u = byId[u.ppid]; } } for (const p of all) if (here.has(p.pid)) { const u = here.has(p.ppid) ? p.ppid : 0; if (!kids[u]) kids[u] = []; kids[u].push(p); } const o = []; const walk = (pid, deep) => { for (const p of (kids[pid] ?? []).sort(cmp)) { const k = kids[p.pid]?.length ?? 0; o.push(Object.assign({}, p, { deep, kids: k })); if (k && (open[p.pid] ?? deep < 2)) walk(p.pid, deep + 1); } }; walk(0, 0); return o; }
        return list.sort(cmp);
    }
    readonly property var sel: picked === null ? null : byId[picked] ?? null
    property var info: null
    function look(): void { const p = picked; if (typeof p !== "number") return; if (!byId[p]) { info = null; return; } D.ask({ do: "proc", pid: p }, d => { if (p === root.picked) root.info = d; }, true); }
    onPickedChanged: { info = null; look(); }
    function act(what: string, v: var): void { const p = sel; if (!p) return; const go = () => D.ask({ do: "act", what, pid: p.pid, start: p.start, value: v ?? null }, d => { if (d) { D.say(what === "term" ? p.name + " was asked to close" : what === "kill" ? p.name + " was ended" : "Done"); root.look(); } }); if (what === "kill") D.confirm({ title: "End " + p.name + " by force?", text: "Process " + p.pid + " stops at once and cannot save anything. Try Close first: that lets it finish properly.", yes: "End by force", danger: true }, go); else if (what === "stop") D.confirm({ title: "Pause " + p.name + "?", text: "It stands still, and its windows freeze, until you continue it.", yes: "Pause" }, go); else if (what === "term") D.confirm({ title: "Close " + p.name + "?", text: "Process " + p.pid + " is asked to end (SIGTERM). Most programs save and close.", yes: "Close it" }, go); else go(); }
    Shortcut { sequence: "Ctrl+F"; onActivated: find.take() }
    Shortcut { sequence: "Delete"; enabled: root.sel !== null && root.sel.kind !== "kernel" && !root.sel.guard; onActivated: root.act("term") }

    Flow { id: tools; width: parent.width - 10; spacing: 8
        Input { id: find; width: 230; icon: "search"; hint: "Name, number or user  (Ctrl F)" }
        Pick { y: 1; options: [["all", "All"], ["app", "Apps"], ["background", "Background"], ["system", "System"], ["heavy", "Heavy"]]; value: root.kind; onPicked: v => root.kind = v }
        Pick { y: 1; options: [["list", "List"], ["tree", "Tree"], ["groups", "Groups"]]; value: root.view; onPicked: v => { root.view = v; root.open = {}; } }
        M { height: 32; text: root.rows.length + " shown, " + root.sum.n + " processes, " + root.sum.threads + " threads" } }
    // What stands out, from means over some 20 seconds rather than one reading
    Flow { id: strip; y: tools.height + 10; width: parent.width - 10; spacing: 8
        Repeater { model: [["cpu", "Processor", p => p.mean.toFixed(1) + " %"], ["mem", "Memory", p => O.mem(p.mem)], ["nv", "RTX", p => p.nv + " %"], ["amd", "Radeon", p => p.amd.toFixed(0) + " %"], ["io", "Storage", p => O.bytes(p.io, true)], ["net", "Network, TCP", p => O.bytes(p.net, true)], ["grow", "Growing memory", p => "+" + O.mem(p.grow) + "/min"]].filter(x => root.sum[x[0]])
            Rectangle { id: s; required property var modelData; readonly property var p: root.sum[modelData[0]]; readonly property bool bad: modelData[0] === "grow"; width: sr.width + 24; height: 28; radius: 7; color: sm.containsMouse ? O.ink_(0.09) : O.ink_(0.04); border { width: 1; color: bad ? Qt.alpha(O.warm, 0.4) : O.line } Row { id: sr; x: 12; height: 28; spacing: 7; T { height: 28; text: s.modelData[1]; color: s.bad ? O.warm : O.faint; font.pixelSize: 11 } T { height: 28; width: Math.min(implicitWidth, 130); text: s.p?.name ?? ""; font.pixelSize: 12 } M { height: 28; text: s.p ? s.modelData[2](s.p) : ""; color: s.bad ? O.warm : O.acc } } MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.view = "list"; root.kind = "all"; find.text = ""; root.sort = s.modelData[0] === "grow" ? "mem" : s.modelData[0]; root.down = true; root.picked = s.p.pid; } } } } }
    Table {
        id: table
        y: strip.y + strip.height + 8; width: parent.width - 10 - (side.visible ? side.width + 14 : 0); height: parent.height - y - 14
        rows: root.rows; sort: root.sort; down: root.down; picked: root.picked; line: D.detailed ? 26 : 30; empty: root.all.length ? "No process fits" : "Reading the processes"
        onSorted: k => { if (root.sort === k) root.down = !root.down; else { root.sort = k; root.down = true; } }
        onChosen: r => { root.picked = r.group ? r.id : r.pid; if (r.group) root.fold(r); }
        onOpened: r => { if (r.kids) root.fold(r); }
        leadWidth: root.view === "list" ? 26 : 44
        lead: Component { Item { readonly property var row: parent?.row ?? null
            Icon { visible: !!row && (row.kids > 0 || !!row.group); x: 6 + (row?.deep ?? 0) * 16; height: parent.height; name: root.isOpen(row) ? "expand_more" : "chevron_right"; size: 16; color: O.dim; MouseArea { anchors.fill: parent; onClicked: root.fold(row) } }
            Icon { x: (root.view === "list" ? 8 : 25) + (row?.deep ?? 0) * 16; height: parent.height; name: row?.guard ? "shield" : ({ app: "web_asset", system: "settings", kernel: "memory", background: "layers" })[row?.kind] ?? "layers"; size: 14; color: row?.kind === "app" ? O.acc : O.faint } } }
        readonly property int room: width
        cols: [{ k: "name", name: "Name", left: true, show: r => r.name + (r.group && r.count > 1 ? "  × " + r.count : "") }, { k: "pid", name: "PID", w: 66, show: r => r.group ? "" : String(r.pid) }, { k: "ppid", name: "Parent", w: 66, min: 1180, show: r => r.group ? "" : String(r.ppid) }, { k: "user", name: "User", w: 74, min: 860, show: r => r.user }, { k: "cpu", name: "CPU", w: 66, show: r => r.cpu.toFixed(1) + " %", tone: r => r.cpu > 20 ? O.warm : r.cpu > 0.5 ? O.acc : O.dim }, { k: "mem", name: "Memory", w: 82, show: r => O.mem(r.mem) }, { k: "share", name: "%", w: 48, min: 760, show: r => (100 * r.mem / (D.mem.total ?? 1)).toFixed(1) }, { k: "nv", name: "RTX", w: 54, show: r => D.nv.state !== "active" ? "–" : r.nv === null ? "N/A" : r.nv.toFixed(0) + " %" }, { k: "amd", name: "Radeon", w: 62, show: r => r.amd === null ? "N/A" : r.amd.toFixed(0) + " %" }, { k: "vram", name: "GPU mem", w: 82, min: 700, show: r => r.vram === null ? "N/A" : r.vram ? O.mem(r.vram) : "0" }, { k: "io", name: "Disk", w: 82, show: r => r.io === null ? "N/A" : r.io ? O.bytes(r.io, true) : "0" }, { k: "net", name: "Net (TCP)", w: 82, show: r => r.net === null ? "N/A" : r.net ? O.bytes(r.net, true) : "0" }, { k: "threads", name: "Threads", w: 62, min: 940, show: r => String(r.threads) }, { k: "nice", name: "Nice", w: 46, min: 1030, show: r => String(r.nice) }, { k: "state", name: "State", w: 74, min: 1090, show: r => ({ R: "running", S: "sleeping", D: "waiting", Z: "zombie", T: "paused", I: "idle" })[r.state] ?? r.state }, { k: "start", name: "Started", w: 96, min: 1280, show: r => O.when(r.start) }].filter(c => !c.min || table.room >= c.min)
    }
    function isOpen(r: var): bool { return !!r && (r.group ? !!open[r.id] : open[r.pid] ?? (r.deep ?? 0) < 2); }
    function fold(r: var): void { const o = Object.assign({}, open); const k = r.group ? r.id : r.pid; o[k] = !isOpen(r); open = o; }

    Panel {
        id: side
        visible: root.sel !== null && root.wide; x: parent.width - width - 10; y: table.y; width: 348; height: table.height; title: root.sel?.name ?? ""; icon: "biotech"; aside: root.sel ? "PID " + root.sel.pid : ""
        property string tab: "about"
        Pick { id: tabs; options: [["about", "Summary"], ["control", "Control"], ["env", "Command"]]; value: side.tab; onPicked: v => side.tab = v }
        Icon { anchors.right: parent.right; height: 30; name: "close"; size: 18; color: O.dim; MouseArea { anchors.fill: parent; onClicked: root.picked = null } }
        Flickable { y: 42; width: parent.width; height: parent.height - 42; contentHeight: sc.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column { id: sc; width: parent.width; spacing: 8
                Column { visible: side.tab === "about"; width: parent.width; spacing: 2
                    component Hist: Item { property string name; property string now; property string k; property color tone: O.acc; property real to: 0; width: parent.width; height: 50; M { text: parent.name; font.pixelSize: 10; color: O.faint } M { anchors.right: parent.right; text: parent.now; color: parent.tone } Spark { y: 16; width: parent.width; height: 26; color: parent.tone; to: parent.to; values: root.info?.history?.[parent.k] ?? [] } }
                    Hist { name: "Processor"; now: O.n(root.sel?.cpu, 1) + " %"; k: "cpu" } Hist { name: "Memory"; now: O.mem(root.sel?.mem); k: "mem"; tone: O.ice }
                    Hist { visible: root.sel?.io !== null; name: "Storage"; now: "R " + O.bytes(root.sel?.read, true) + "  W " + O.bytes(root.sel?.write, true); k: "io"; tone: O.steel } Hist { visible: root.sel?.net !== null; name: "Network, TCP only"; now: "↓ " + O.bytes(root.sel?.down, true) + "  ↑ " + O.bytes(root.sel?.up, true); k: "net"; tone: O.steel }
                    Hist { visible: (root.sel?.amd ?? 0) > 0 || (root.sel?.amdMem ?? 0) > 0; name: "Radeon"; now: O.n(root.sel?.amd, 1) + " %, " + O.mem(root.sel?.amdMem); k: "amd"; to: 100 } Hist { visible: (root.sel?.nvMem ?? 0) > 0; name: "RTX"; now: O.n(root.sel?.nv, 0) + " %, " + O.mem(root.sel?.nvMem); k: "nv"; to: 100 }
                    P { visible: (root.sel?.grow ?? 0) > 0; color: O.warm; text: "Its memory has grown steadily, by about " + O.mem(root.sel?.grow) + " a minute. Normal while something loads; if it never stops, it may be leaking." }
                    Item { width: 1; height: 4 }
                    Fact { name: "Kind"; value: (root.sel?.guard ? "protected, " : "") + ({ app: "has a window", background: "background", system: "system", kernel: "part of the kernel" })[root.sel?.kind] } Fact { name: "User"; value: (root.sel?.user ?? "–") + (root.info?.privileged ? ", privileged" : "") } Fact { name: "Started"; value: O.when(root.sel?.start) } Fact { name: "Parent"; value: (root.byId[root.sel?.ppid]?.name ?? "–") + " " + (root.sel?.ppid ?? "") }
                    Fact { name: "Own share of memory (PSS)"; value: O.mem(root.info?.pss) } Fact { name: "In swap"; value: O.mem(root.info?.swap) } Fact { name: "Most memory so far"; value: O.mem(root.info?.peak) } Fact { name: "Threads, open files"; value: O.n(root.sel?.threads, 0) + ", " + O.n(root.info?.files, 0) } Fact { name: "Locked down"; value: [root.info?.seccomp ? "seccomp" : "", root.info?.nnp ? "no new rights" : ""].filter(x => x).join(", ") || "no" } }
                Column { visible: side.tab === "control"; width: parent.width; spacing: 10
                    readonly property bool can: !!root.info?.mine
                    P { visible: !parent.can; text: root.info ? "This process belongs to " + root.info.user + ". It can be looked at, but only your own programs can be changed here." : "" } P { visible: !!root.sel?.guard; color: O.ice; text: "Protected: the desktop or the system needs it, so it cannot be ended here." }
                    Row { spacing: 8; Btn { text: "Close"; icon: "close"; enabled: parent.parent.can && !root.sel?.guard; onClicked: root.act("term") } Btn { text: "End by force"; danger: true; enabled: parent.parent.can && !root.sel?.guard; onClicked: root.act("kill") } }
                    Row { spacing: 8; Btn { text: root.sel?.state === "T" ? "Continue" : "Pause"; icon: root.sel?.state === "T" ? "play_arrow" : "pause"; enabled: parent.parent.can && !root.sel?.guard; onClicked: root.act(root.sel.state === "T" ? "cont" : "stop") } }
                    Dial { enabled: parent.can; opacity: enabled ? 1 : 0.4; title: "Priority (nice)"; from: -20; to: 19; given: root.info?.nice ?? 0; show: v => v + (v < 0 ? ", goes first" : v > 0 ? ", steps back" : ", normal"); onPicked: v => root.act("nice", v) }
                    T { text: "Processor threads it may use"; color: O.dim; font.pixelSize: 12 }
                    Grid { id: aff; columns: 8; spacing: 5; enabled: parent.can; opacity: enabled ? 1 : 0.4; readonly property int mask: root.info?.affinity ?? 0
                        Repeater { model: D.cpu.threads?.length ?? 0; Rectangle { required property int index; readonly property bool on: Math.floor(aff.mask / Math.pow(2, index)) % 2 === 1; width: 33; height: 26; radius: 5; color: on ? O.acc_(0.2) : O.ink_(0.05); border { width: 1; color: on ? O.acc_(0.6) : O.line } M { anchors.centerIn: parent; text: index; color: parent.on ? O.acc : O.faint } MouseArea { anchors.fill: parent; onClicked: { const b = Math.pow(2, parent.index), m = aff.mask + (parent.on ? -b : b); if (m > 0) root.act("affinity", m); } } } } }
                    P { text: "Two neighbours, such as 0 and 1, share one core. Priority and threads last until the program ends." } }
                Column { visible: side.tab === "env"; width: parent.width; spacing: 8
                    component Code: Column { property string name; property var t; visible: !!t; width: parent.width; spacing: 3; M { text: parent.name; font.pixelSize: 10; color: O.faint } TextEdit { width: parent.width; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere; color: O.ink; selectionColor: O.acc_(0.4); font { family: O.num; pixelSize: 11 } text: parent.t ?? ""; textFormat: TextEdit.PlainText } }
                    Code { name: "Program"; t: root.info?.exe ?? (root.info ? "Not readable: it belongs to another user" : "") } Code { name: "Command"; t: (root.info?.cmd ?? []).join(" ") } Code { name: "Folder"; t: root.info?.cwd } Code { name: "Control group"; t: root.info?.cgroup } Code { name: "Environment, passwords and keys hidden"; t: (root.info?.env ?? []).join("\n") } }
            } }
    }
}
