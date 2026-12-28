import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
// One annotation, drawn in the pixels of the picture. Blur, pixels and redaction are not drawn here: the service puts
// them into the picture itself, and this only shows a stand-in while the area is being moved.
Item {
    id: root
    property var d: ({})
    property Item base          // the picture, for the magnifier
    property bool draft: false  // being moved: the picture underneath does not have it yet
    property bool hush: false   // its text is being typed elsewhere
    property real tw: 0        // how large its text turned out
    property real th: 0
    readonly property string kind: d.type ?? ""
    readonly property color ink: d.color ?? "#ff5a4f"
    readonly property real thick: d.width ?? 4
    anchors.fill: parent; opacity: d.alpha ?? 1
    Loader { anchors.fill: parent; sourceComponent: ({ line: path, arrow: path, pen: path, marker: path, rect: box, ellipse: oval, highlight: light, text: words, number: num, spotlight: spot, magnifier: lens, image: pic, pixelate: hide, blur: hide, redact: hide })[root.kind] ?? null }
    Component { id: path; Shape { preferredRendererType: Shape.CurveRenderer
        readonly property real ang: Math.atan2(root.d.y2 - root.d.y1, root.d.x2 - root.d.x1); readonly property real len: Math.hypot(root.d.x2 - root.d.x1, root.d.y2 - root.d.y1); readonly property real head: root.kind === "arrow" ? Math.min(len, root.thick * 3.2 + 8) : 0
        ShapePath { strokeColor: root.ink; strokeWidth: root.kind === "marker" ? root.thick * 4 : root.thick; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: { const d = root.d; if (root.kind === "line") return `M${d.x1} ${d.y1}L${d.x2} ${d.y2}`; if (root.kind === "arrow") { const k = head * 0.8; return `M${d.x1} ${d.y1}L${d.x2 - Math.cos(ang) * k} ${d.y2 - Math.sin(ang) * k}`; }
                const p = d.pts ?? []; if (!p.length) return ""; let s = `M${p[0][0]} ${p[0][1]}`; if (p.length < 3) return s + p.slice(1).map(q => `L${q[0]} ${q[1]}`).join("") + (p.length === 1 ? "h0.1" : ""); for (let i = 1; i < p.length - 1; i++) s += `Q${p[i][0]} ${p[i][1]} ${(p[i][0] + p[i + 1][0]) / 2} ${(p[i][1] + p[i + 1][1]) / 2}`; return s + `L${p[p.length - 1][0]} ${p[p.length - 1][1]}`; } } }
        ShapePath { strokeColor: head > 0 ? root.ink : "transparent"; strokeWidth: Math.min(3, root.thick * 0.5); joinStyle: ShapePath.RoundJoin; fillColor: head > 0 ? root.ink : "transparent"; PathSvg { path: { if (root.kind !== "arrow") return ""; const d = root.d, p = a => `${d.x2 - Math.cos(ang + a) * head} ${d.y2 - Math.sin(ang + a) * head}`; return `M${d.x2} ${d.y2}L${p(0.46)}L${p(-0.46)}z`; } } } } }
    Component { id: box; Item { Rectangle { x: root.d.x; y: root.d.y; width: root.d.w; height: root.d.h; radius: root.d.radius ?? 0; color: root.d.fill ? root.ink : "transparent"; border { width: root.d.fill ? 0 : root.thick; color: root.ink } antialiasing: true } } }
    Component { id: oval; Shape { preferredRendererType: Shape.CurveRenderer; ShapePath { strokeColor: root.d.fill ? "transparent" : root.ink; strokeWidth: root.thick; fillColor: root.d.fill ? root.ink : "transparent"; PathAngleArc { centerX: root.d.x + root.d.w / 2; centerY: root.d.y + root.d.h / 2; radiusX: Math.max(0.5, root.d.w / 2 - root.thick / 2); radiusY: Math.max(0.5, root.d.h / 2 - root.thick / 2); startAngle: 0; sweepAngle: 360 } } } }
    Component { id: light; Item { Rectangle { x: root.d.x; y: root.d.y; width: root.d.w; height: root.d.h; radius: 2; color: root.ink; opacity: 0.38 } } }
    Component { id: words; Item { Text { visible: !root.hush; onImplicitWidthChanged: root.tw = implicitWidth; onImplicitHeightChanged: root.th = implicitHeight; Component.onCompleted: { root.tw = implicitWidth; root.th = implicitHeight; } x: root.d.x; y: root.d.y; text: root.d.text ?? ""; color: root.ink; textFormat: Text.PlainText; font { family: root.d.font ?? "Inter"; pixelSize: root.d.size ?? 28; weight: Font.DemiBold } Rectangle { visible: !!root.d.fill; z: -1; anchors { fill: parent; margins: -(root.d.size ?? 28) * 0.28 } radius: (root.d.size ?? 28) * 0.28; color: Qt.color(root.ink).hslLightness > 0.55 ? "#e6101317" : "#f2ffffff" } } } }
    Component { id: num; Item { Rectangle { readonly property real s: root.d.size ?? 34; x: root.d.x - s / 2; y: root.d.y - s / 2; width: s; height: s; radius: s / 2; color: root.ink; antialiasing: true; border { width: Math.max(1.5, s * 0.06); color: "#ffffff" } Text { anchors.centerIn: parent; text: root.d.n ?? 1; color: Qt.color(root.ink).hslLightness > 0.72 ? "#0b0d10" : "#ffffff"; font { family: "Inter"; pixelSize: parent.s * 0.52; weight: Font.Bold } } } } }
    Component { id: spot; Shape { preferredRendererType: Shape.CurveRenderer; ShapePath { strokeColor: "transparent"; fillColor: Qt.rgba(0, 0, 0, 0.62); fillRule: ShapePath.OddEvenFill; PathSvg { path: { const d = root.d, W = root.width, H = root.height, r = Math.min(d.radius ?? 12, d.w / 2, d.h / 2); return `M0 0H${W}V${H}H0z M${d.x + r} ${d.y}H${d.x + d.w - r}A${r} ${r} 0 0 1 ${d.x + d.w} ${d.y + r}V${d.y + d.h - r}A${r} ${r} 0 0 1 ${d.x + d.w - r} ${d.y + d.h}H${d.x + r}A${r} ${r} 0 0 1 ${d.x} ${d.y + d.h - r}V${d.y + r}A${r} ${r} 0 0 1 ${d.x + r} ${d.y}z`; } } } } }
    Component { id: lens; Item { readonly property real s: Math.min(root.d.w, root.d.h); readonly property real mag: root.d.zoom ?? 2; readonly property real sw: root.d.w / mag; readonly property real sh: root.d.h / mag
        Item { x: root.d.x; y: root.d.y; width: root.d.w; height: root.d.h
            ShaderEffectSource { id: src; anchors.fill: parent; visible: false; sourceItem: root.base; live: true; smooth: true; sourceRect: Qt.rect((root.d.sx ?? root.d.x + root.d.w / 2) - sw / 2, (root.d.sy ?? root.d.y + root.d.h / 2) - sh / 2, sw, sh) } Rectangle { id: lm; anchors.fill: parent; radius: s / 2; visible: false; layer.enabled: true; antialiasing: true }
            Rectangle { anchors.fill: parent; radius: s / 2; color: "#0b0d10" } MultiEffect { anchors.fill: parent; source: src; maskEnabled: true; maskSource: lm; maskThresholdMin: 0.5; maskSpreadAtMin: 1 } Rectangle { anchors.fill: parent; radius: s / 2; color: "transparent"; antialiasing: true; border { width: Math.max(2, root.thick); color: root.ink } } } } }
    Component { id: pic; Item { Image { x: root.d.x; y: root.d.y; width: root.d.w; height: root.d.h; source: O.url(root.d.src ?? ""); asynchronous: false; mipmap: true } } }
    Component { id: hide; Item { visible: root.draft; Rectangle { x: root.d.x; y: root.d.y; width: root.d.w; height: root.d.h; color: root.kind === "redact" ? root.d.color ?? "#0b0d10" : "#d9343a42" } } }
}
