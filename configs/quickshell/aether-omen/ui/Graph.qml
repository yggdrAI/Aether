import QtQuick
import QtQuick.Shapes
import qs.core
// Time runs to the left; a gap means there was no reading. Rest the pointer on it for exact values.
Item {
    id: root
    property var lines: []       // [key, name, colour]
    property int secs: D.window
    property real from: 0
    property real to: 0          // 0: grows with the data
    property real least: 1       // smallest top when it grows
    property string unit: ""
    property var show: v => v.toFixed(0) + root.unit
    property real limit: 0
    property bool bare: false
    property bool facts: false   // least, average and most below
    property real lead: bare ? 0 : 46
    readonly property real w: width - lead
    readonly property real h: height - (bare ? 0 : 20) - (facts ? 20 : 0)
    property var data_: []
    property real peak: 1
    readonly property real low: from
    readonly property real high: to || peak
    readonly property real shift: !bare && secs <= 300 && D.moving ? (1 - D.phase) * w / secs : 0
    function nice(v: real): real { const p = Math.pow(10, Math.floor(Math.log10(v))); return [1, 1.5, 2, 3, 4, 5, 7.5, 10].map(k => k * p).find(k => k >= v) ?? v; }
    function at(v: real): real { return h - Math.max(-0.02, Math.min(1.02, (v - low) / Math.max(1e-6, high - low))) * h; }
    function load(): void {
        if (!visible || w < 2) return;
        const t = D.live?.t ?? 0; const all = lines.map(l => D.series(l[0], secs)); if (!to) peak = nice(Math.max(least, ...all.map(s => s.reduce((m, p) => p[1] !== null && p[1] > m ? p[1] : m, 0))) * 1.05);
        // No more points than there is room for: the highest of each stretch, stretches fixed in time so that the line does not flicker
        const gap = secs <= 300 ? 34 : secs <= 3600 ? 45 : 400, step = secs / Math.max(20, w / (bare ? 3 : 2.2));
        data_ = all.map(s => { const runs = []; let run = [], was = 0, slot = -1, top = null; const put = () => { if (top !== null) run.push(Qt.point((top[0] - t + secs) / secs * w, at(top[1]))); top = null; };
            for (const p of s) { if (p[1] === null || was && p[0] - was > gap) { put(); if (run.length > 1) runs.push(run); run = []; slot = -1; } if (p[1] !== null) { const n = Math.floor(p[0] / step); if (n !== slot) { put(); slot = n; top = p; } else if (p[1] > top[1]) top = p; } was = p[0]; }
            const end = s[s.length - 1]; if (top !== null && end && end[1] !== null) top = end; put(); if (run.length > 1) runs.push(run); return { runs, s }; });
    }
    Connections { target: D; function onRevChanged() { root.load(); } }
    onSecsChanged: load()
    onVisibleChanged: load()
    onWidthChanged: load()
    onHeightChanged: load()
    onLinesChanged: load()
    Component.onCompleted: load()
    Repeater { model: root.bare ? 0 : 3; Item { id: grid; required property int index; y: Math.round(root.h * index / 2); width: root.width
        Rectangle { x: root.lead; width: root.w; height: 1; color: O.ink_(0.06) }
        T { y: index === 0 ? -2 : index === 2 ? -12 : -8; width: root.lead - 8; horizontalAlignment: Text.AlignRight; color: O.faint; font { family: O.num; pixelSize: 10 } text: root.show(root.low + (root.high - root.low) * (1 - index / 2)) } } }
    Repeater { model: root.bare ? 0 : 3; T { required property int index; x: root.lead + (index === 0 ? 0 : index === 1 ? root.w / 2 - width / 2 : root.w - width); y: root.h + 6; color: O.faint; font { family: O.num; pixelSize: 10 } text: index === 2 ? "now" : (s => s >= 7200 ? "−" + +(s / 3600).toFixed(1) + " h" : s >= 60 ? "−" + +(s / 60).toFixed(1) + " min" : "−" + s + " s")(root.secs * (1 - index / 2)) } }
    Item {
        x: root.lead; width: root.w; height: root.h; clip: true
        Rectangle { visible: root.limit > 0 && root.limit < root.high; y: root.at(root.limit); width: parent.width; height: 1; color: Qt.alpha(O.hot, 0.45) }
        Repeater {
            model: root.lines
            Shape {
                id: one
                required property int index
                required property var modelData
                readonly property var runs: root.data_[index]?.runs ?? []
                x: root.shift; width: root.w; height: root.h; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: -1; fillGradient: LinearGradient { x1: 0; y1: 0; x2: 0; y2: root.h; GradientStop { position: 0; color: Qt.alpha(one.modelData[2], one.index ? 0.05 : 0.16) } GradientStop { position: 1; color: Qt.alpha(one.modelData[2], 0) } }
                    PathMultiline { paths: one.runs.map(r => [Qt.point(r[0].x, root.h), ...r, Qt.point(r[r.length - 1].x, root.h), Qt.point(r[0].x, root.h)]) } }
                ShapePath { strokeColor: one.modelData[2]; strokeWidth: 1.5; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathMultiline { paths: one.runs } }
            }
        }
        Repeater { model: root.lines; Rectangle { required property int index; required property var modelData; readonly property var end: { const r = root.data_[index]?.runs ?? [], l = r[r.length - 1]; return l?.[l.length - 1] ?? null; } visible: end !== null && end.x > root.w - 8 && !root.bare; x: root.w - 3; y: (end?.y ?? 0) - 2; width: 4; height: 4; radius: 2; color: modelData[2] } }
        Rectangle { visible: spot.hovered && !root.bare; x: spot.point.position.x; width: 1; height: parent.height; color: O.ink_(0.3) }
        HoverHandler { id: spot; enabled: !root.bare }
    }
    Row { visible: root.facts; x: root.lead; y: root.height - 16; spacing: 16; Repeater { model: root.facts && root.lines.length === 1 ? [["Least", "min"], ["Average", "avg"], ["Most", "max"]] : []; M { required property var modelData; height: 16; font.pixelSize: 10; color: O.faint; text: { D.rev; const s = D.stat(root.lines[0][0], root.secs); return modelData[0] + " " + (s ? root.show(s[modelData[1]]) : "–"); } } } }
    Rectangle {
        visible: spot.hovered && !root.bare; readonly property real u: spot.point.position.x / root.w
        x: root.lead + (u > 0.6 ? spot.point.position.x - width - 10 : spot.point.position.x + 10); y: 4; width: tip.width + 20; height: tip.height + 14; radius: 12; color: "#f014161a"
        Column { id: tip; x: 10; y: 7; spacing: 2; Repeater { model: parent.visible ? root.lines : []; T { required property var modelData; required property int index; color: modelData[2]; font.pixelSize: 11
            text: { const s = root.data_[index]?.s ?? [], at = (D.live?.t ?? 0) - root.secs * (1 - parent.parent.u); const p = s.reduce((b, q) => q[1] !== null && Math.abs(q[0] - at) < Math.abs((b?.[0] ?? -1e9) - at) ? q : b, null); return modelData[1] + "  " + (p && Math.abs(p[0] - at) < Math.max(20, root.secs / 60) ? root.show(p[1]) : "–"); } } } }
    }
}
