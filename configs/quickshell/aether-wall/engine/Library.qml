pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The wallpaper files. Indexing, thumbnails and conversion run in the aether-wall script,
// as short-lived background jobs.
Singleton {
    id: root
    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || Config.home + "/.cache") + "/aether-wall"
    readonly property string tool: Config.home + "/.local/bin/aether-wall"
    property var items: []
    property var byPath: ({})
    property var proxies: ({})
    readonly property var categories: [...new Set(items.map(i => i.category))].sort()
    property string message: ""       // short feedback for the manager
    property bool busy: scanner.running || importer.running
    readonly property string converting: job?.path ?? ""
    property var job: null
    property var queue: []
    property var failed: ({})

    function url(p: string): string { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
    function local(u: string): string { return decodeURIComponent(u.replace(/^file:\/\//, "")); }
    function scan(): void { if (scanner.running) scanner.again = true; else scanner.running = true; }
    function importFiles(urls: var, category: string): void {
        const files = urls.map(u => local(u.toString()));
        if (!files.length || importer.running) return;
        importer.command = [tool, "import", ...files, ...(category ? ["--to", category] : [])];
        message = "Importing…"; importer.running = true;
    }
    function trash(path: string): void { Quickshell.execDetached(["gio", "trash", path]); rescan.restart(); }
    function say(text: string): void { message = text; quiet.restart(); }

    // The file to play: a lighter copy if one is needed and ready, else the original ("" if unplayable)
    function playable(it: var, smooth: bool): string {
        const p = Config.c.performance;
        const over = (p.maxHeight && it.h > p.maxHeight) || (p.maxFps && it.fps > p.maxFps + 1);
        if (!over && !smooth && it.hard && it.fmt !== "GIF") return it.path;
        const key = Qt.md5([it.path, it.ns, it.h > p.maxHeight ? p.maxHeight : 0, it.fps > p.maxFps + 1 ? p.maxFps : 0, smooth ? 1 : 0].join("|"));
        if (proxies[key]) return proxies[key].file;
        if (!failed[key] && job?.key !== key && !queue.some(q => q.key === key)) { queue.push({ key, path: it.path, args: [it.path, key, p.maxHeight, p.maxFps, smooth ? "1" : "0"] }); Qt.callLater(work); }
        return it.fmt === "GIF" ? "" : it.path;
    }
    function work(): void {
        if (job || !queue.length) return;
        job = queue.shift();
        converter.command = [tool, "_proxy", ...job.args.map(String)];
        converter.running = true;
    }

    Process {
        id: scanner
        property bool again: false
        command: [root.tool, "scan"]
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("scan:", text.trim()) }
        onExited: if (again) { again = false; running = true; }
    }
    Process {
        id: importer
        stdout: StdioCollector { onStreamFinished: root.say(text.trim().split("\n")[0]) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("import:", text.trim()) }
    }
    Process {
        id: converter
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("convert:", text.trim()) }
        onExited: code => { if (code) root.failed[root.job.key] = true; root.job = null; root.work(); }
    }
    Timer { id: rescan; interval: 400; onTriggered: root.scan() }
    Timer { id: quiet; interval: 4000; onTriggered: root.message = "" }
    FileView {
        path: root.cache + "/library.json"; blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let list = []; try { list = JSON.parse(text()).items; } catch (e) { return; }
            const map = {}; for (const i of list) map[i.path] = i;
            root.byPath = map; root.items = list.filter(i => i.kind !== "broken");
        }
    }
    FileView {
        path: root.cache + "/proxies.json"; blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: try { root.proxies = JSON.parse(text()); } catch (e) {}
    }
    Component.onCompleted: scan()
}
