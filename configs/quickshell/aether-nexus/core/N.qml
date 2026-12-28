pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

// State of the window and its line to the service (`aether-nexus daemon`), which does the actual work.
Singleton {
    id: root
    property bool up: false            // on screen
    property bool on: socket.connected
    property bool known: false         // settings have arrived
    property string view: "search"     // search, ai, settings
    property string page: "ai"         // of the settings
    property string q: ""
    property string cat: "all"
    property var items: []
    property int sel: 0
    property bool touched: false       // you moved the selection yourself
    property bool busy: false
    property string mode: ""
    property var conf: ({})
    property var ai: ({})
    property var confirm: null
    property var job: null
    property string out: ""
    property int chunk: -1             // how much of the output is here; pieces can overtake the first answer
    property var early: []
    property var card: null            // a longer text from a plugin
    property bool side: false
    property var detail: null
    property int act: 0
    property string note: ""
    property bool noteBad: false
    property real clock: Date.now() / 1000
    property var hub: null             // takes the keys, see shell.qml
    readonly property var item: items[sel] ?? null
    property real room: 620            // width of the list
    property bool tallScreen: false
    readonly property int cols: items[0]?.kind === "emoji" ? Math.max(5, Math.floor(room / 66)) : room < 460 ? 1 : 2
    property real wave: 1
    property bool near: false              // the pointer is over the window
    property point ptr: Qt.point(0.5, 0.5) // the pointer over the window, 0 to 1
    NumberAnimation { id: come; target: root; property: "wave"; from: 0; to: 1; duration: Theme.stagger ? Theme.time("launcher", 460) : 1 }
    // Items as they are laid out: tiles of a group share rows, everything else has its own
    readonly property var rows: { const l = items, out = []; for (let i = 0; i < l.length;) { const a = l[i], head = a.group && l[i - 1]?.group !== a.group ? a.group : ""; let n = 1; if (a.tile) while (n < cols && l[i + n]?.tile && l[i + n].group === a.group) n++; out.push({ head, from: i, n, tile: !!a.tile, best: mode === "found" && i === 0 }); i += n; } return out; }
    readonly property int row: rows.findIndex(r => sel >= r.from && sel < r.from + r.n)
    readonly property var cats: [["all", "All"], ["apps", "Apps"], ["windows", "Windows"], ["files", "Files"], ["folders", "Folders"], ["recent", "Recent"], ["settings", "Settings"], ["commands", "Commands"], ["processes", "Processes"], ["clipboard", "Clipboard"], ["bookmarks", "Bookmarks"], ["music", "Music"], ["plugins", "Plugins"]].filter(c => conf.search?.sources?.[c[0]] !== false)
    signal focusField()
    signal gone()
    signal plugins()
    signal saved(string what)

    // ---- the service
    property var waiting: ({})
    property var held: []
    property int next: 1
    property real seq: 0
    function call(m: string, p: var, done: var, failed: var): void {
        const id = next++, line = JSON.stringify({ id, m, p: p ?? {} }) + "\n"; waiting[id] = { done, failed };
        if (socket.connected) { socket.write(line); socket.flush(); } else held.push(line);
    }
    function ask(m: string, p: var, done: var): void { call(m, p, r => { if (done) done(r); }, e => { root.busy = false; if (e !== "early") root.say(e, true); }); }
    function hear(line: string): void {
        let j; try { j = JSON.parse(line); } catch (e) { return; }
        if (!j.ev && j.id) { const w = waiting[j.id]; delete waiting[j.id]; if (!w) return; if (j.e !== undefined) { if (w.failed) w.failed(j.e); } else if (w.done) w.done(j.r); return; }
        switch (j.ev) {
        case "results": if (j.seq === seq) { busy = j.more; mode = j.mode; if (j.items.length || !j.more) fill(j.items); } break;
        case "window": command(j); break;
        case "fresh": if (up && view === "search" && mode === "home" && !q && !side) again_(); break;
        case "say": say(j.text, j.bad); break;
        case "conf": conf = j.conf; ai = j.ai; break;
        case "job": if (job && j.job.id === job.id) job = j.job; break;
        case "out": if (job && j.id === job.id) { if (chunk < 0) early.push(j); else if (j.n > chunk) { chunk = j.n; out = (out + j.add).slice(-60000); } } break;
        case "ai": hearAi(j); break;
        }
    }
    Socket {
        id: socket
        path: (Quickshell.env("NEXUS_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-nexus.sock"
        connected: true
        parser: SplitParser { onRead: line => root.hear(line) }
        onConnectionStateChanged: {
            if (connected) {
                root.call("hello", {}, r => { root.conf = r.conf; root.ai = r.ai; root.known = true; if (r.open) root.command(r.open); else root.search(); });
                for (const l of root.held) write(l); flush(); root.held = [];
            } else { const lost = Object.values(root.waiting); root.waiting = {}; for (const w of lost) if (w.failed) w.failed("The service was restarted"); again.restart(); }
        }
        onError: again.restart()
    }
    Timer { id: again; interval: 600; onTriggered: { socket.connected = false; socket.connected = true; } }

    // ---- opening and closing
    function command(e: var): void {
        const w = e.do === "toggle" ? (up ? "close" : "open") : e.do;
        if (w === "close") return hide();
        show(); if (w === "ai") goAi(e.text ?? "", []); else if (w === "settings") goSettings("ai");
        else if (w === "flow") ask("flow.run", { name: (e.text ?? "").split(" ")[0], input: (e.text ?? "").split(" ").slice(1).join(" ") }, take);
        else if (e.text) q = e.text;
    }
    function show(): void { leave.stop(); if (!up) { up = true; if ((conf.look?.effects ?? "full") === "full") come.restart(); mouse = Qt.point(-1, -1); view = "search"; ask("opened"); clock = Date.now() / 1000; } focusField(); look.restart(); }
    function hide(): void { if (!up) return; up = false; leave.restart(); }
    Timer { id: leave; interval: 160; onTriggered: { root.dropConfirm(); if (root.job?.state !== "running") root.job = null; root.card = null; root.side = false; root.note = ""; root.cat = "all"; root.view = "search"; if (root.q) root.q = ""; else root.search(); root.gone(); } }
    Timer { running: root.up; interval: 1000; repeat: true; onTriggered: { root.clock = Date.now() / 1000; if (root.view === "search" && root.items.some(i => i.until > 0 && i.until <= root.clock)) root.search(); } }
    function say(t: string, bad: bool): void { if (!t) return; note = t; noteBad = bad ?? false; quiet.interval = Math.min(9000, 1600 + t.length * 45); quiet.restart(); }
    Timer { id: quiet; onTriggered: root.note = "" }

    // ---- search
    onQChanged: { side = false; search(); }
    onCatChanged: { side = false; search(); }
    function search(): void { touched = false; seq = Math.max(seq + 1, Date.now()); call("query", { q, cat, seq }, null, null); }
    function again_(): void { seq = Math.max(seq + 1, Date.now()); touched = true; call("query", { q, cat, seq }, null, null); }
    function fill(l: var): void {
        const was = item?.id, before = sel; const same = l.length === items.length && l.every((x, i) => x.id === items[i].id && x.title === items[i].title && x.sub === items[i].sub && x.hint === items[i].hint && x.fill === items[i].fill && x.group === items[i].group && x.on === items[i].on);
        if (!same) items = l; const at = !was ? -1 : l[before]?.id === was ? before : l.findIndex(x => x.id === was); sel = touched ? (at >= 0 ? at : Math.max(0, Math.min(before, l.length - 1))) : 0;
    }
    function move(d: int): void { // up and down, over rows
        if (!rows.length) return; touched = true; const one = d === 1 || d === -1, r = rows[Math.max(0, row)], t = rows[one ? (row + d + rows.length) % rows.length : Math.max(0, Math.min(rows.length - 1, row + d))];
        sel = t.from + (t.tile ? Math.min(r.tile ? sel - r.from : 0, t.n - 1) : 0);
    }
    function hop(d: int): bool { if (!rows[row]?.tile || sel + d < 0 || sel + d >= items.length) return false; touched = true; sel += d; return true; } // left and right, over tiles
    function verb(i: var): string { return ({ app: "Open", folder: "Open", file: "Open", recent: "Open", window: "Switch", workspace: "Go there", sum: "Copy", emoji: "Copy", clip: "Copy", search: "Search", shell: "Check and run", ai: "Ask", web: "Open", setting: "Open", bookmark: "Open", process: "End" })[i?.kind] ?? "Run"; }
    function menu(): void { if (!item?.id || item.kind === "emoji") return; side = true; act = 0; look.restart(); }
    function quiet_(id: string): void { ask("act", { item: { id }, action: "", q: "", quiet: true }, take); }
    function turn(d: int): void { const i = cats.findIndex(c => c[0] === cat); cat = cats[(i + d + cats.length) % cats.length][0]; }
    onItemChanged: look.restart()
    Timer { id: look; interval: 60; onTriggered: root.lookAt() }
    function lookAt(): void { if (!item?.id) { side = false; detail = null; return; } if (!up && !detail) return; const id = item.id; call("detail", { id }, d => { if (root.item?.id === id) { root.detail = d; root.act = 0; } }, null); }
    function details(): void { if (side) side = false; else menu(); }
    function run(action: string): void {
        if (!item) return; if (!item.id) return;
        busy = true; ask("act", { item: { id: item.id, kind: item.kind, title: item.title, sub: item.sub, icon: item.icon, img: item.img }, action, q }, take);
    }
    // A pointer that merely rests where a result appears does not select it
    property point mouse: Qt.point(-1, -1)
    function moved(p: point): bool { const was = mouse; mouse = p; return was.x >= 0 && Math.abs(was.x - p.x) + Math.abs(was.y - p.y) > 1; }
    function star(): void { if (!item?.id) return; ask("favourite", { item }, on => { say(on ? "Added to favourites" : "Removed from favourites", false); if (!q) again_(); }); }
    /// What the service answered to an action
    function take(r: var): void {
        busy = false; if (!r || typeof r !== "object") return;
        if (r.confirm) { dropConfirm(); confirm = r.confirm; return; }
        if (r.say) say(r.say, false);
        if (r.job) openJob(r.job);
        if (r.text) { card = r.text; return; }
        if (r.items) { mode = "answer"; touched = false; items = r.items; sel = 0; side = false; }
        if (r.ai) goAi(r.ai.text, r.ai.with);
        if (r.view) goSettings(r.view === "settings" ? "ai" : r.view);
        if (r.query !== undefined) { cat = "all"; q = r.query; focusField(); }
        if (r.plugins) plugins();
        if (r.close) { if (r.say) hold.restart(); else hide(); } else if (r.again) { side = false; again_(); }
        saved("");
    }
    Timer { id: hold; interval: 420; onTriggered: root.hide() }

    // ---- confirming and running
    function dropConfirm(): void { if (confirm?.token) call("reject", { token: confirm.token }, null, null); confirm = null; focusField(); }
    function approve(phrase: string, trust: bool, terminal: var): void {
        if (!confirm?.token) return; const c = confirm;
        ask("approve", { token: c.token, phrase, trust, terminal }, r => { if (root.confirm === c) root.confirm = null; root.focusField(); root.take(r); });
    }
    function prepare(cmd: string, source: string): void { ask("prepare", { cmd, source }, c => { root.dropConfirm(); root.confirm = c; }); }
    function openJob(id: string): void { out = ""; chunk = -1; early = []; job = { id, state: "running", command: "", begin: Date.now() / 1000 }; ask("job", { id }, j => { if (root.job?.id !== id) return; let t = j.out; for (const x of root.early) if (x.n > j.n) t += x.add; root.chunk = Math.max(j.n, ...root.early.map(x => x.n)); root.early = []; root.out = t.slice(-60000); if (root.job.state === "running") root.job = j; }); }

    // ---- assistant
    property string chat: ""
    property bool writing: false
    property var attach: []            // "system", "file:/x" ...
    property string draft: ""
    readonly property ListModel msgs: ListModel {}
    readonly property ListModel live: ListModel {} // blocks of the answer being written
    signal wrote()
    function goAi(text: string, attached: var): void { side = false; card = null; job = null; view = "ai"; for (const a of attached ?? []) if (!attach.includes(a)) attach = attach.concat([a]); draft = text; focusField(); if (text && ai.ready && !writing) send(); }
    function send(): void {
        const t = draft.trim(); if (!t || writing) return; writing = true;
        call("ai.send", { chat, text: t, with: attach }, r => { root.draft = ""; root.attach = []; root.openChat(r.chat, true); }, e => { root.writing = false; root.say(e, true); });
    }
    function openChat(id: string, writes: bool): void {
        chat = id; ask("ai.chat", { chat: id }, c => {
            if (root.chat !== id) return; root.msgs.clear(); root.live.clear(); let w = false;
            for (const m of c.msgs) { if (m.state === "live") { w = true; for (const b of m.blocks) root.live.append({ j: JSON.stringify(b) }); } root.msgs.append({ me: m.me, state_: m.state, j: JSON.stringify(m) }); }
            root.writing = w; root.wrote();
        });
    }
    function newChat(): void { if (writing) return; chat = ""; msgs.clear(); live.clear(); attach = []; focusField(); }
    function stopAi(): void { if (chat) call("ai.stop", { chat }, null, null); }
    function hearAi(e: var): void {
        if (e.chat !== chat || e.i >= msgs.count) return;
        while (live.count > e.from) live.remove(live.count - 1);
        for (const b of e.blocks) live.append({ j: JSON.stringify(b) });
        if (e.state !== "live") {
            const blocks = []; for (let i = 0; i < live.count; i++) blocks.push(JSON.parse(live.get(i).j));
            const m = JSON.parse(msgs.get(e.i).j); m.blocks = blocks; m.state = e.state; m.note = e.note; m.text = e.text; msgs.set(e.i, { me: false, state_: e.state, j: JSON.stringify(m) }); live.clear(); writing = false;
        }
        wrote();
    }

    // ---- settings
    function goSettings(p: string): void { side = false; card = null; page = p; view = "settings"; }
    function at(path: string): var { return path.split(".").reduce((o, k) => o?.[k], conf); }
    function set(path: string, value: var): void { ask("conf.set", { path, value }, () => root.saved(path)); }

    // ---- keys
    function seqOf(e: var): string {
        const names = { [Qt.Key_Escape]: "Escape", [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "Return", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down", [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Backspace]: "Backspace", [Qt.Key_Delete]: "Delete", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_PageUp]: "PageUp", [Qt.Key_PageDown]: "PageDown", [Qt.Key_Space]: "Space", [Qt.Key_Insert]: "Insert" };
        let k = names[e.key]; if (!k && e.key >= 33 && e.key <= 126) k = String.fromCharCode(e.key); if (!k && e.key >= Qt.Key_F1 && e.key <= Qt.Key_F12) k = "F" + (e.key - Qt.Key_F1 + 1); if (!k) return "";
        const m = e.modifiers; return (m & Qt.ControlModifier ? "Ctrl+" : "") + (m & Qt.AltModifier ? "Alt+" : "") + (m & Qt.ShiftModifier ? "Shift+" : "") + (m & Qt.MetaModifier ? "Super+" : "") + k;
    }
    function is(s: string, name: string): bool { return s !== "" && s.toLowerCase() === String(conf.keys?.[name] ?? "").toLowerCase(); }
    function pretty(k: string): string { return String(k ?? "").replace("Return", "Enter").replace("Control", "Ctrl").replace("SUPER", "Super").replace(/\s*\+\s*/g, " "); }
    function size(n: real): string { for (const u of ["B", "KB", "MB", "GB"]) { if (n < 1000) return (u === "B" || n >= 100 ? n.toFixed(0) : n.toFixed(1)) + " " + u; n /= 1000; } return n.toFixed(1) + " TB"; }
    function left(t: real): string { const s = Math.max(0, Math.ceil(t - clock)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s % 60).padStart(2, "0"); }
}
