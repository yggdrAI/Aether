import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.components
Page {
    id: root
    property string game: ""
    property int pane: 0
    readonly property bool own: game !== "" && !!(D.conf.overlays ?? {})[game]
    readonly property var o: (game ? (D.conf.overlays ?? {})[game] : null) ?? D.conf.overlay ?? ({})
    function put(k: string, v: var): void { const n = Object.assign({}, o, { [k]: v }); if (game) D.set("overlays", Object.assign({}, D.conf.overlays, { [game]: n })); else D.set("overlay", n); }
    readonly property var names: [["fps", "Frames a second"], ["lows", "Slowest 1 % and 0.1 %"], ["graph", "Frame time graph"], ["cpu", "Processor load"], ["cpuTemp", "Processor heat"], ["gpu", "RTX load"], ["gpuTemp", "RTX heat"], ["gpuWatts", "RTX power"], ["vram", "Graphics memory"], ["ram", "Memory"]]
    readonly property var known: { const s = new Set(Object.keys(D.conf.overlays ?? {})); for (const g of D.conf.games ?? []) s.add(g); if (D.play) s.add(D.play.name); return [...s]; }
    Panel { width: root.width - 10; visible: !D.caps.mango; title: "MangoHud is missing"; icon: "info"; P { text: "Frame rates come from MangoHud, the usual Linux overlay, which draws inside the game. Without it everything here works except frames a second. Install it in a terminal:  sudo pacman -S mangohud lib32-mangohud" } }
    Panel { width: root.width - 10; title: D.play ? D.play.name : "No game is running"; icon: "sports_esports"; lit: !!D.play?.hooked; aside: D.play ? (D.play.hooked ? "Frames are measured" : D.play.waiting ? "Waiting for the first frames" : "Started without MangoHud, so there are no frame rates") : ""
        Row { width: parent.width; spacing: 26; visible: !!D.play?.hooked; component V: Column { property string n; property string v; M { text: parent.n; font.pixelSize: 10; color: O.faint } T { text: parent.v; font { family: O.display; pixelSize: 28; weight: Font.Light } color: O.acc } } V { n: "Now"; v: O.n(D.play?.fps, 0) } V { n: "Average"; v: O.n(D.play?.sum?.avg, 0) } V { n: "Lowest"; v: O.n(D.play?.sum?.min, 0) } V { n: "Highest"; v: O.n(D.play?.sum?.max, 0) } V { n: "1 % LOW"; v: O.n(D.play?.sum?.low1, 0) } V { n: "0.1 % LOW"; v: O.n(D.play?.sum?.low01, 0) } V { n: "Spikes"; v: O.n(D.play?.sum?.spikes, 0) } Spark { width: Math.max(60, parent.width - 640); height: 48; values: D.play?.graph ?? [] } }
        P { visible: !D.play?.hooked; text: "Start a game through Omen to measure it. In Steam: right-click the game, Properties, Launch options:\n    " + Quickshell.env("HOME") + "/.local/bin/aether-omen play %command%\nFrom a terminal:  aether-omen play program" } }
    Flows {
        Panel { width: root.part(2); height: 560; title: "Preview"; aside: "With the readings of this moment"
            Row { id: gm; spacing: 8; T { height: 30; text: "Settings for"; color: O.dim; font.pixelSize: 12 } Drop { width: 190; options: [["", "Every game"], ...root.known.map(g => [g, g])]; value: root.game; onPicked: v => root.game = v } Btn { visible: root.own; height: 30; text: "As for every game"; onClicked: { const n = Object.assign({}, D.conf.overlays); delete n[root.game]; D.set("overlays", n); } } }
            Rectangle { id: pv; y: 42; width: parent.width; height: parent.height - 96; radius: 8; clip: true; gradient: Gradient { GradientStop { position: 0; color: "#33424f" } GradientStop { position: 1; color: "#12181d" } } Repeater { model: 9; Rectangle { required property int index; x: index * pv.width / 8; width: 1; height: pv.height; color: O.ink_(0.05) } }
                readonly property string at: root.o.place ?? "top-left"
                Osd { o: root.o; readonly property real m: (root.o.margin ?? 14); transformOrigin: Item.TopLeft; scale: Math.min(1, (pv.width - 2 * m) / width, (pv.height - 2 * m) / height); x: pv.at.endsWith("left") ? m : pv.at.endsWith("right") ? pv.width - width * scale - m : (pv.width - width * scale) / 2; y: pv.at.startsWith("top") ? m : pv.height - height * scale - m } }
            Row { anchors.bottom: parent.bottom; spacing: 8; Btn { text: D.live?.overlayOn ? "Hide over the desktop" : "Show over the desktop"; icon: "picture_in_picture"; on: D.live?.overlayOn ?? false; onClicked: D.ask({ do: "overlay", on: !D.live.overlayOn }, null) } T { height: 32; text: "Drawn by Omen, click-through"; color: O.faint; font.pixelSize: 11 } } }
        Panel { width: root.part(2); height: 560; title: "Look"; Pick { id: tb; options: [[0, "What"], [1, "Place and size"], [2, "Colours"]]; value: root.pane; onPicked: v => root.pane = v }
            Column { y: 42; width: parent.width; visible: root.pane === 0; spacing: 8
                Pick { options: [["compact", "Compact"], ["detailed", "Detailed"], ["graph", "Graph"], ["minimal", "Minimal"]]; value: root.o.layout; onPicked: v => root.put("layout", v) }
                Repeater { model: root.names; Flip { required property var modelData; key: ""; title: modelData[1]; on: (root.o.parts ?? []).includes(modelData[0]); onFlipped: v => root.put("parts", root.names.map(n => n[0]).filter(k => k === modelData[0] ? v : (root.o.parts ?? []).includes(k))) } } }
            Column { y: 42; width: parent.width; visible: root.pane === 1; spacing: 8
                Row { spacing: 10; T { height: 30; text: "Drawn by"; color: O.dim } Pick { options: [["mangohud", "MangoHud, inside the game"], ["aether", "Omen, over the game"]]; value: root.o.engine; onPicked: v => root.put("engine", v) } }
                Grid { columns: 3; spacing: 6; Repeater { model: [["top-left", "Top left"], ["top-center", "Top"], ["top-right", "Top right"], ["bottom-left", "Bottom left"], ["bottom-center", "Bottom"], ["bottom-right", "Bottom right"]]; Btn { required property var modelData; width: 116; text: modelData[1]; on: root.o.place === modelData[0]; onClicked: root.put("place", modelData[0]) } } }
                component Dl: Dial { property string k; given: root.o[k] ?? 0; onPicked: v => root.put(k, v) }
                Dl { k: "size"; title: "Letters"; unit: " px"; from: 10; to: 40 } Dl { k: "gap"; title: "Space between lines"; unit: " px"; from: 0; to: 12 } Dl { k: "margin"; title: "Space to the edge"; unit: " px"; from: 0; to: 80 }
                Row { spacing: 10; T { height: 30; text: "Refreshed every"; color: O.dim } Pick { options: [[0.5, "0.5 s"], [1, "1 s"], [2, "2 s"]]; value: root.o.rate; onPicked: v => root.put("rate", v) } }
                Row { spacing: 10; T { height: 30; text: "Show and hide with"; color: O.dim } Drop { options: [["Shift_R+F12", "Right Shift + F12"], ["Shift_R+F11", "Right Shift + F11"], ["Shift_L+F12", "Left Shift + F12"], ["Control_L+F12", "Left Ctrl + F12"], ["Shift_L+F10", "Left Shift + F10"]]; value: root.o.hotkey; onPicked: v => root.put("hotkey", v) } }
                P { font.pixelSize: 11; color: O.faint; text: "The key belongs to MangoHud and works inside the game." } }
            Column { y: 42; width: parent.width; visible: root.pane === 2; spacing: 10
                Dl { k: "back"; title: "Dark glass behind it"; from: 0; to: 1; step: 0.05; show: v => Math.round(v * 100) + " %" } Dl { k: "alpha"; title: "Opacity of everything"; from: 0.2; to: 1; step: 0.05; show: v => Math.round(v * 100) + " %" } Dl { k: "round"; title: "Round corners"; unit: " px"; from: 0; to: 24 }
                Flip { key: ""; title: "Border"; on: root.o.border ?? false; onFlipped: v => root.put("border", v) }
                Row { spacing: 10; T { height: 30; text: "Letters"; color: O.dim } Pick { options: [["aether", "JetBrains Mono"], ["sans", "Inter"]]; value: root.o.face; onPicked: v => root.put("face", v) } }
                Repeater { model: [["accent", "Accent"], ["ink", "Text"]]; Row { id: cr; required property var modelData; spacing: 8; T { width: 70; height: 28; text: cr.modelData[1]; color: O.dim } Repeater { model: ["#f5f6f8", "#bcd6ff", "#9cc7ec", "#ffb04a", "#8df0b0", "#c6a8ff"]; Rectangle { required property string modelData; width: 28; height: 28; radius: 7; color: modelData; border { width: String(root.o[cr.modelData[0]]).toLowerCase() === modelData ? 3 : 0; color: O.acc } MouseArea { anchors.fill: parent; onClicked: root.put(cr.modelData[0], parent.modelData) } } } } } } } }
    Panel { width: root.width - 10; title: "With games"; Column { width: parent.width; Flip { key: "gameOverlay"; title: "Show Omen's own overlay when a game starts"; note: "Only for games set to be drawn by Omen" } Flip { key: "gameRecord"; title: "Record every game"; note: "Kept under Telemetry Replay" } } }
}
