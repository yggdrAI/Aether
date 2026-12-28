pragma Singleton
import QtQuick
import Quickshell
import qs.core
import qs.components
// Obsidian: white on black. The only colour is what the cover brings, and it stays behind the glass.
Singleton {
    id: root
    readonly property color ink: "#f6f6f7"
    readonly property color dark: "#0a0a0c"
    readonly property color dim: ink_(0.64)
    readonly property color faint: ink_(0.42)
    readonly property color line: ink_(0.08)
    readonly property string font: "Inter"
    readonly property string display: "Inter Display"
    function ink_(a: real): color { return Qt.rgba(0.965, 0.965, 0.972, a); }
    // Two colours of the cover: the liveliest one, and the one most unlike it
    property color a: "#3a3d44"
    property color b: "#1c1e23"
    Behavior on a { ColorAnimation { duration: Theme.ms(900); easing.type: Easing.InOutSine } }
    Behavior on b { ColorAnimation { duration: Theme.ms(900); easing.type: Easing.InOutSine } }
    readonly property var found: q.colors
    onFoundChanged: pick()
    function pick(): void {
        const all = [...found]; if (!S.cover || !all.length) { a = "#3a3d44"; b = "#1c1e23"; return; }
        const life = c => c.hsvSaturation * (0.35 + 0.65 * c.hsvValue) * (c.hsvValue < 0.12 ? 0.2 : 1), order = all.sort((x, y) => life(y) - life(x)), one = order[0];
        const far = c => Math.abs(c.r - one.r) + Math.abs(c.g - one.g) + Math.abs(c.b - one.b), two = order.slice(1).sort((x, y) => far(y) * (0.4 + life(y)) - far(x) * (0.4 + life(x)))[0] ?? one;
        const calm = (c, v) => Qt.hsva(Math.max(0, c.hsvHue), Math.min(0.72, c.hsvSaturation), Math.min(v, Math.max(0.24, c.hsvValue)), 1); a = calm(one, 0.62); b = calm(two, 0.46);
    }
    ColorQuantizer { id: q; source: S.url(S.cover); depth: 3; rescaleSize: 64 }
}
