pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// cliphist keeps the history; entries flagged as passwords are skipped by it
Singleton {
    id: root
    property var items: []
    readonly property string cache: Quickshell.env("XDG_RUNTIME_DIR") + "/aether-clip"
    function refresh(): void { list.running = true; }
    function copy(id: string): void { Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "_", id]); }
    function remove(line: string): void { remover.command = ["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "_", line]; remover.running = true; items = items.filter(i => i.line !== line); }
    function clear(): void { Quickshell.execDetached(["sh", "-c", 'cliphist wipe; rm -rf "$1"', "_", cache]); items = []; }

    Process { running: true; command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"] }
    Process { running: true; command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"] }
    Process { id: remover }
    Process {
        id: list
        // Prints the list, then writes thumbnails (kept in RAM) for recent images
        command: ["sh", "-c", 'mkdir -p -m 700 "$1"; cliphist list | head -n 80 | tee "$1/list"; grep -a "\\[\\[ binary data" "$1/list" | head -n 12 | cut -f1 | while read -r i; do [ -s "$1/$i" ] || cliphist decode "$i" > "$1/$i"; done', "_", root.cache]
        stdout: StdioCollector {
            onStreamFinished: root.items = text.split("\n").filter(l => l.includes("\t")).map(line => {
                const t = line.indexOf("\t"), id = line.slice(0, t), preview = line.slice(t + 1);
                const m = preview.match(/^\[\[ binary data (.+?) (\w+) (\d+x\d+) \]\]$/);
                return { id, line, preview: m ? `${m[2].toUpperCase()} image  ·  ${m[3]}  ·  ${m[1]}` : preview, image: m ? `file://${root.cache}/${id}` : "" };
            })
        }
    }
}
