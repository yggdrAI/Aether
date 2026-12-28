import QtQuick
import QtQuick.Shapes
import qs.core
// The overlay as it is drawn over a game, and as the preview. Only real readings; "–" while there is none.
Rectangle {
    id: root
    FontLoader { id: aether; source: "../fonts/JetBrainsMono-Medium.ttf" }
    property var o: D.live?.overlay ?? ({})
    readonly property var parts: o.parts ?? []
    readonly property var g: D.play
    readonly property int fs: o.size ?? 18
    readonly property color ink: o.ink ?? "#f5f6f8"
    readonly property color tint: o.accent ?? "#bcd6ff"
    readonly property bool wide: o.layout === "minimal"
    readonly property bool more: o.layout === "detailed"
    readonly property var rows: { const p = k => parts.includes(k), r = []; const f = g?.fps, w = g?.worst ?? {}, sm = g?.sum ?? {};
        if (p("fps")) r.push(["FPS", O.n(f, 0), g?.frame ? O.n(g.frame, 1) + " ms" : ""]);
        if (o.layout === "minimal") { if (p("cpuTemp")) r.push(["CPU", O.n(D.cpu.temp, 0) + "°", ""]); if (p("gpuTemp")) r.push(["GPU", O.n(D.nv.temp, 0) + "°", ""]); return r; }
        if (p("lows")) r.push(["1 %", O.n(sm.low1, 0), "0.1 %  " + O.n(sm.low01, 0)]); if (more) r.push(["AVG", O.n(sm.avg, 0), O.n(sm.min, 0) + " to " + O.n(sm.max, 0)]);
        if (o.layout === "graph") return r;
        if (p("cpu") || p("cpuTemp")) r.push(["CPU", p("cpu") ? O.n(D.cpu.util, 0) + " %" : "", p("cpuTemp") ? O.n(D.cpu.temp, 0) + "°" + (more ? "  " + O.n(D.cpu.watts, 0) + " W" : "") : ""]);
        if (p("gpu") || p("gpuTemp")) r.push(["GPU", p("gpu") ? O.n(D.nv.util, 0) + " %" : "", (p("gpuTemp") ? O.n(D.nv.temp, 0) + "°" : "") + (p("gpuWatts") ? "  " + O.n(D.nv.watts, 0) + " W" : "")]);
        if (p("vram")) r.push(["VRAM", O.gib(D.nv.used), "GiB"]); if (p("ram")) r.push(["RAM", O.gib(D.mem.used), "GiB"]); if (more) r.push(["CLK", O.n(D.nv.core, 0), O.n(D.cpu.top, 0) + " MHz"]); return r; }
    width: c.width + 2 * pad; height: c.height + 2 * pad
    readonly property real pad: Math.round(fs * 0.6)
    opacity: o.alpha ?? 1; radius: o.round ?? 10; color: Qt.rgba(0.02, 0.025, 0.03, o.back ?? 0.55); border { width: o.border ? 1 : 0; color: Qt.alpha(tint, 0.4) }
    component W: Text { color: root.ink; font { family: root.o.face === "sans" ? O.font : aether.name || O.font; pixelSize: root.fs; weight: Font.Medium; features: ({ "tnum": 1 }) } textFormat: Text.PlainText }
    Column { id: c; x: root.pad; y: root.pad; spacing: root.o.gap ?? 3
        Grid { columns: root.wide ? 99 : 1; columnSpacing: root.fs; rowSpacing: root.o.gap ?? 3; Repeater { model: root.rows; Row { id: r; required property var modelData; spacing: root.fs * 0.5; W { width: root.wide ? implicitWidth : root.fs * 2.7; text: r.modelData[0]; color: root.tint } W { width: root.wide ? implicitWidth : root.fs * 2.9; horizontalAlignment: Text.AlignRight; text: r.modelData[1] } W { visible: !root.wide; opacity: 0.75; font.pixelSize: root.fs * 0.8; anchors.verticalCenter: parent.verticalCenter; text: r.modelData[2] } } } }
        Item { id: gr; visible: root.parts.includes("graph") && !root.wide; width: root.fs * 11; height: root.fs * (root.o.layout === "graph" ? 4 : 2.2); readonly property var v: root.g?.graph ?? []
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(root.ink, 0.25) } W { visible: !gr.v.length; font.pixelSize: root.fs * 0.62; opacity: 0.6; text: "frame times: no game" }
            Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; ShapePath { strokeColor: root.tint; strokeWidth: 1.4; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: gr.v.length < 2 ? [] : gr.v.map((x, i) => Qt.point(i / (gr.v.length - 1) * gr.width, gr.height - Math.min(1, x / Math.max(33, ...gr.v)) * gr.height)) } } } } }
}
