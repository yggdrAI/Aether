import QtQuick
import qs.core
import qs.ui
import qs.components
// What runs, what still runs without a window, and what happens when the last window is closed
Item {
    id: root
    property var list: []
    property var log: []
    property int alone: 0
    property bool wait: true
    property string pick: ""
    property string sort: "mem"
    property bool down: true
    property string show: "all"
    readonly property var order: ({ window: 0, minimised: 1, tray: 2, background: 3 })
    readonly property var states: ({ window: "Open", minimised: "Put away", tray: "Tray icon only", background: "No window" })
    readonly property var rows: {
        const k = sort, v = r => k === "state" ? order[r.state] : r[k];
        const l = list.filter(r => show === "all" || (show === "hidden") === (r.state !== "window"));
        return l.slice().sort((a, b) => (typeof v(a) === "string" ? v(a).localeCompare(v(b)) : v(a) - v(b)) * (down ? -1 : 1));
    }
    readonly property var sel: list.find(r => r.id === pick) ?? null
    readonly property int cores: (D.cpu.threads ?? []).length || 16
    readonly property var hidden: list.filter(r => r.windows === 0)
    function rule(r: var): string { return ({ complete: "Ends", graceful: "Asked to end", ask: "Asks you" })[r.does] ?? "Stays"; }
    function load(): void { D.ask({ do: "apps" }, d => { root.list = d ?? []; root.wait = false; }, true); D.ask({ do: "applog" }, d => { root.log = d?.list ?? []; root.alone = d?.alone ?? 0; }, true); }
    Component.onCompleted: load()
    Timer { interval: 5000; repeat: true; running: D.shown && D.on; onTriggered: root.load() }
    Timer { id: soon; interval: 1200; onTriggered: root.load() }
    function quit(): void { const a = root.sel; D.confirm({ title: "Quit " + a.name + "?", text: a.windows ? "Its windows are closed the normal way, so it can ask about unsaved work. What is left of it is then asked to end." : "It has no window. It is asked to end and gets time to save.", yes: "Quit" }, () => D.ask({ do: "appquit", pid: a.pid, start: a.start }, () => { D.say("Asked " + a.name + " to end"); soon.restart(); })); }
    function force(): void { const a = root.sel; D.confirm({ title: "End " + a.name + " by force?", text: "All " + a.procs.length + " of its processes end at once. Unsaved work and running downloads are lost. Try Quit first.", yes: "End by force", danger: true }, () => D.ask({ do: "appkill", pid: a.pid, start: a.start, sure: true }, () => soon.restart())); }

    Flow {
        id: tools; width: parent.width - 10; spacing: 10
        Pick { options: [["all", "Everything"], ["open", "Open"], ["hidden", "Out of sight"]]; value: root.show; onPicked: v => root.show = v }
        Btn { height: 30; icon: "refresh"; onClicked: root.load() }
        M { height: 30; text: root.wait ? "Looking" : root.hidden.length ? root.hidden.length + " without a window, holding " + O.mem(root.hidden.reduce((s, r) => s + r.mem, 0)) : "Nothing runs without a window" }
    }
    Table {
        id: t; y: tools.height + 12; width: parent.width - 10 - (side.visible ? side.width + 14 : 0); height: Math.max(200, (parent.height - y) * 0.56)
        rows: root.rows; picked: root.pick; line: 36; sort: root.sort; down: root.down; empty: root.wait ? "Looking" : "Nothing here"
        onChosen: r => root.pick = r.id
        onSorted: k => { if (root.sort === k) root.down = !root.down; else { root.sort = k; root.down = k !== "name"; } }
        lead: Component { Icon { readonly property var row: parent?.row ?? null; x: 8; height: parent.height; name: ({ window: "select_window", minimised: "minimize", tray: "nest_display", background: "visibility_off" })[row?.state] ?? "apps"; size: 16; color: row?.state === "window" ? O.acc : row?.windows === 0 ? O.warm : O.dim } }
        leadWidth: 26
        cols: [{ k: "name", name: "Program", left: true, show: r => r.name }, { k: "state", name: "State", w: 120, show: r => root.states[r.state], tone: r => r.windows === 0 ? O.warm : O.dim },
            { k: "mem", name: "Own memory", w: 100, show: r => O.mem(r.mem) }, { k: "cpu", name: "Of one core", w: 96, show: r => O.n(r.cpu * root.cores, 1) + " %", tone: r => r.cpu * root.cores > 5 && r.state !== "window" ? O.warm : O.dim },
            ...(t.width > 700 ? [{ k: "count", name: "Processes", w: 84, show: r => r.procs.length }] : []), { k: "does", name: "After closing", w: 116, show: r => root.rule(r), tone: r => r.does === "leave" ? O.faint : O.ink }]
    }
    Page {
        id: low; y: t.y + t.height + 14; width: t.width + 10; height: parent.height - y
        Flows {
            Panel {
                width: low.part(2); height: 318; title: "After the last window closes"
                Column { width: parent.width; spacing: 8
                    Flip { key: "close"; title: "End programs that stay behind"; note: D.conf.closeTray === "complete" ? "Asked to end, never forced. Unfinished downloads are waited for" : "Asked to end, never forced. Downloads and sound are waited for" }
                    Dial { key: "closeGrace"; title: "Time to end by themselves"; unit: " s"; from: 3; to: 60 }
                    T { height: 22; text: "Programs with a tray icon"; color: O.dim; font.pixelSize: 12 }
                    Pick { options: [["ask", "Ask me"], ["complete", "End"], ["allow", "Let them stay"]]; value: D.conf.closeTray; onPicked: v => D.set("closeTray", v) }
                    P { font.pixelSize: 11; color: O.faint; text: "Left alone in any case: terminals and what you start in them, services, and anything the desktop needs." } }
            }
            Panel {
                width: low.part(2); height: 318; title: "What happened"; aside: root.alone ? root.alone + " ended by themselves" : ""
                P { visible: !root.log.length; color: O.faint; text: "Nothing yet. Programs that end with their window are not listed." }
                ListView { anchors.fill: parent; clip: true; model: root.log.length; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                    delegate: Item { id: e; required property int index; readonly property var r: root.log[index] ?? ({}); width: ListView.view.width; height: 40
                        T { width: parent.width - 100; height: 20; text: e.r.app ?? ""; font.pixelSize: 12 } T { anchors.right: parent.right; height: 20; text: O.when(e.r.t); color: O.faint; font.pixelSize: 11 }
                        T { y: 18; width: parent.width; height: 18; text: (e.r.what ?? "") + (e.r.mem > 1e6 ? ", " + O.mem(e.r.mem) + " free again" : ""); color: ["stuck", "forced"].includes(e.r.kind) ? O.warm : O.dim; font.pixelSize: 11 } } }
            }
        }
    }
    Panel {
        id: side; visible: root.sel !== null && root.width > 860; x: parent.width - width - 10; y: t.y; width: 340; height: parent.height - y - 14; title: root.sel?.name ?? ""; aside: root.sel ? root.states[root.sel.state] : ""
        Column {
            id: sc; width: parent.width; spacing: 8
            Fact { name: "Own memory"; value: O.mem(root.sel?.mem) } Fact { name: "Processor now"; value: O.n((root.sel?.cpu ?? 0) * root.cores, 1) + " % of a core" } Fact { name: "Processor so far"; value: O.secs(root.sel?.cpuSecs ?? 0) } Fact { name: "Running since"; value: O.when(root.sel?.since) } Fact { name: "Sound"; value: root.sel?.sound ? "Playing or recording" : "Silent" }
            T { height: 24; text: "After its last window closes"; color: O.dim; font.pixelSize: 12 }
            Drop { width: parent.width; enabled: !(root.sel?.barred ?? true); opacity: enabled ? 1 : 0.4; value: root.sel?.choice ?? ""; options: [["", "Follow the general rule"], ["complete", "End completely"], ["graceful", "Only ask it to end"], ["tray", "Stay while it has a tray icon"], ["allow", "Let it run in the background"], ["ask", "Ask me each time"]]
                onPicked: v => D.ask({ do: "apppolicy", class: root.sel.class, policy: v }, () => root.load()) }
            P { visible: !!text; font.pixelSize: 11; color: O.faint; text: root.sel?.why ?? "" }
            Row { spacing: 8; Btn { text: "Quit"; strong: true; enabled: !(root.sel?.barred ?? true); onClicked: root.quit() } Btn { text: "By force"; danger: true; enabled: !(root.sel?.barred ?? true) && !root.sel?.terminal; onClicked: root.force() } Btn { text: "Process"; onClicked: Nav.go("processes", "", root.sel.pid) } }
            T { height: 24; text: (root.sel?.procs.length ?? 0) + (root.sel?.procs.length === 1 ? " process" : " processes"); color: O.dim; font.pixelSize: 12 }
        }
        ListView { y: sc.height + 4; width: parent.width; height: Math.max(0, parent.height - y); clip: true; boundsBehavior: Flickable.StopAtBounds
            readonly property var tree: { const p = root.sel?.procs ?? [], out = [], add = (q, d) => { out.push([q, d]); p.filter(x => x.ppid === q.pid && x !== q).forEach(x => add(x, d + 1)); }; p.filter(x => !p.some(y => y.pid === x.ppid)).forEach(x => add(x, 0)); return out; }
            model: tree.length
            delegate: Item { id: pr; required property int index; readonly property var r: ListView.view.tree[index] ?? null; width: ListView.view.width; height: 22; T { x: Math.min(5, pr.r?.[1] ?? 0) * 12; width: parent.width - x - 120; height: 22; text: pr.r?.[0].name ?? ""; font.pixelSize: 11 } T { anchors.right: parent.right; height: 22; text: (pr.r?.[0].pid ?? "") + "   " + O.mem(pr.r?.[0].mem); color: O.faint; font.pixelSize: 11 } } }
    }
}
