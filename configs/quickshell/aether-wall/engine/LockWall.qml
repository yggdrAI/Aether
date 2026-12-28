import QtQuick
import Quickshell
import Quickshell.Io
import qs.face

// Works out the picture for the lock screen ahead of time and writes it down, so locking never
// waits for anything. Slideshows and collections move on after each unlock. Also fetches the
// weather, if you turned it on: the lock screen itself never uses the network.
Scope {
    id: root
    readonly property string runtime: Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")
    readonly property var source: Look.c.wall.source ?? { type: "desktop" }
    property var weather: null
    property string user: ""
    property string face: ""

    function entry(path: string, mon: string): var {
        const i = Library.byPath[path]; if (!i || i.kind === "broken") return null;
        return { kind: i.kind, still: i.kind === "image" ? i.path : (i.poster || i.thumb || ""), file: i.kind === "video" ? Library.playable(i, false) : "", qsb: i.qsb ?? "", w: i.w, h: i.h, name: i.name, opt: Engine.options(path, mon) };
    }
    function pick(step: bool): string {
        const f = Engine.flatten(source).src; if (!f) return "";
        if (f.type === "wallpaper") return f.id;
        const show = Engine.showOf(f), items = show ? Engine.itemsOf(show) : []; if (!items.length) return "";
        const st = Engine.place("lock|" + f.type + ":" + f.id);
        if (step || !items.includes(st.hist[st.pos])) { st.hist = st.hist.filter(p => items.includes(p)); st.pos = st.hist.length - 1; Engine.step(st, items, show.order, 1); }
        return st.hist[st.pos] ?? "";
    }
    function work(step: bool): void {
        const out = { user, face, weather: Look.c.info.weather ? weather : null };
        if (source.type === "desktop") {
            for (const m in Engine.showing) { const e = Engine.showing[m] ? entry(Engine.showing[m].path, m) : null; if (e) { out[m] = e; if (!out["*"] || m === Engine.monitor) out["*"] = e; } }
        } else { const e = entry(pick(step), "*"); if (e) out["*"] = e; }
        const t = JSON.stringify(out); if (t !== file.last) { file.last = t; file.setText(t); }
    }
    Timer { id: soon; interval: 200; running: true; onTriggered: root.work(false) }
    Connections { target: Look; function onCChanged() { soon.restart(); } }
    Connections { target: Library; function onItemsChanged() { soon.restart(); } }
    Connections { target: Engine; function onShowingChanged() { soon.restart(); } function onMinuteChanged() { if (root.source.type === "schedule") soon.restart(); } }
    onWeatherChanged: soon.restart()
    FileView { id: file; property string last; path: root.runtime + "/aether-lock-wall.json"; atomicWrites: true; printErrors: false }
    FileView { // "open" after a correct password
        path: root.runtime + "/aether-lock.state"; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { const t = text().trim(); if (t === "open" && root.source.type !== "desktop") root.work(true); if (t === "secure") Engine.locked = true; else if (t === "open") Engine.locked = false; }
    }
    Process {
        running: true
        command: ["sh", "-c", "getent passwd \"$(id -u)\" | cut -d: -f5 | cut -d, -f1; [ -r \"$HOME/.face\" ] && echo \"$HOME/.face\""]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n"); root.user = l[0].trim(); root.face = (l[1] ?? "").trim(); soon.restart(); } }
    }

    // ---- weather, from open-meteo.com: only the coordinates of the place you typed are sent
    readonly property bool wants: Look.c.info.weather && Look.c.weather.lat !== null
    readonly property string where: wants ? `${Look.c.weather.lat},${Look.c.weather.lon},${Look.c.weather.fahrenheit}` : ""
    onWhereChanged: { weather = null; if (wants) ask.running = true; }
    Timer { interval: 1800000; repeat: true; running: root.wants; onTriggered: ask.running = true }
    Process {
        id: ask
        command: ["curl", "-sf", "--max-time", "15", `https://api.open-meteo.com/v1/forecast?latitude=${Look.c.weather.lat}&longitude=${Look.c.weather.lon}&current=temperature_2m,weather_code,is_day${Look.c.weather.fahrenheit ? "&temperature_unit=fahrenheit" : ""}`]
        stdout: StdioCollector {
            onStreamFinished: try {
                const n = JSON.parse(text).current, k = n.weather_code;
                root.weather = { t: n.temperature_2m, icon: k === 0 ? (n.is_day ? "sunny" : "clear_night") : k <= 2 ? (n.is_day ? "partly_cloudy_day" : "partly_cloudy_night") : k === 3 ? "cloud" : k <= 48 ? "foggy" : k <= 67 || k >= 80 && k <= 82 ? "rainy" : k <= 86 ? "weather_snowy" : "thunderstorm" };
            } catch (e) {}
        }
    }
}
