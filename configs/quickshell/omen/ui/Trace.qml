import QtQuick
import QtQuick.Shapes
// A recorded line; `other` is a second session over it, both counted from their start
Item {
    id: root
    property var t: []
    property var v: []
    property var t2: []
    property var v2: []
    property string name
    property string unit
    property real from: 0
    property real to: 1
    property real at: 0
    property color color: O.acc
    property int dig: 0
    property real most: 0
    signal sought(real s)
    readonly property real w: width
    readonly property real h: height - 20
    readonly property var lim: { let m = 0; for (const x of v) if (x !== null && x > m) m = x; for (const x of v2) if (x !== null && x > m) m = x; return most || Math.max(1, m * 1.12); }
    function find(ts: var, x: real): int { let a = 0, b = ts.length - 1; while (a < b) { const m = (a + b) >> 1; if (ts[m] < x) a = m + 1; else b = m; } return a > 0 && Math.abs(ts[a - 1] - x) < Math.abs(ts[a] - x) ? a - 1 : a; }
    function val(ts: var, vs: var, x: real): var { if (!ts.length || x > ts[ts.length - 1] + 5) return null; return vs[find(ts, x)] ?? null; }
    function paths(ts: var, vs: var): var { const o = []; let r = []; const a = Math.max(0, find(ts, from) - 1), b = Math.min(ts.length - 1, find(ts, to) + 1); for (let i = a; i <= b; i++) { if (vs[i] === null || vs[i] === undefined) { if (r.length > 1) o.push(r); r = []; } else r.push(Qt.point((ts[i] - from) / Math.max(1, to - from) * w, h - Math.min(1.02, vs[i] / lim) * (h - 3))); } if (r.length > 1) o.push(r); return o; }
    readonly property var stat: { let lo = 1e18, hi = -1e18, s = 0, n = 0; for (let i = 0; i < t.length; i++) if (t[i] >= from && t[i] <= to && v[i] !== null) { lo = Math.min(lo, v[i]); hi = Math.max(hi, v[i]); s += v[i]; n++; } return n ? [lo, s / n, hi] : null; }
    M { height: 16; text: root.name; font.pixelSize: 10; color: root.color } M { anchors.right: parent.right; height: 16; font.pixelSize: 10; text: (root.stat ? "Least " + root.stat[0].toFixed(root.dig) + "   average " + root.stat[1].toFixed(root.dig) + "   most " + root.stat[2].toFixed(root.dig) : "No reading") + "     " } 
    M { x: root.width * 0.36; height: 16; color: O.ink; text: O.n(root.val(root.t, root.v, root.at), root.dig) + " " + root.unit + (root.t2.length ? "   vs " + O.n(root.val(root.t2, root.v2, root.at), root.dig) : "") }
    Item { y: 18; width: root.w; height: root.h; clip: true
        Rectangle { y: root.h - 1; width: parent.width; height: 1; color: O.ink_(0.1) } Rectangle { width: parent.width; height: 1; color: O.ink_(0.05) }
        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; ShapePath { strokeColor: O.ink_(0.42); strokeWidth: 1.2; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathMultiline { paths: root.t2.length ? root.paths(root.t2, root.v2) : [] } } ShapePath { strokeColor: root.color; strokeWidth: 1.4; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathMultiline { paths: root.paths(root.t, root.v) } } }
        Rectangle { x: (root.at - root.from) / Math.max(1, root.to - root.from) * root.w; width: 1; height: root.h; color: O.warm }
        MouseArea { anchors.fill: parent; preventStealing: true; onPressed: e => root.sought(root.from + e.x / width * (root.to - root.from)); onPositionChanged: e => root.sought(root.from + Math.max(0, Math.min(1, e.x / width)) * (root.to - root.from)) } }
}
