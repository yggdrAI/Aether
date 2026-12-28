import QtQuick
import Quickshell.Wayland
import qs.components

// Keeps the status icons readable over an immersive window. Once in a while it looks at the
// part of the window behind them, picks light or dark icons, and adds glass only if neither
// can be read, or if the app has buttons or text there: the smallest amount that is enough.
Item {
    id: root
    property var toplevel: null // null: nothing to look at
    property rect area          // the icons, in screen pixels
    property size screenSize
    property bool dark: false   // icons are dark
    property real glass: 0      // opacity of the glass, 0 for none
    readonly property int cols: 64
    readonly property real scaled: cols / Math.max(1, area.width) // one scale for both ways: a aether-capture keeps its proportions
    readonly property int rows: Math.max(1, Math.round(area.height * scaled))
    readonly property real wanted: 4.5 // contrast to reach
    onToplevelChanged: { empty = 0; reader.picture = ""; if (toplevel) first.restart(); }
    onAreaChanged: if (toplevel) first.restart()

    function luminance(r: real, g: real, b: real): real {
        const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
    }
    function contrast(a: real, b: real): real { return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05); }
    function tint(isDark: bool): color { const g = Theme.glass, h = Math.max(0, g.hslHue); return isDark ? Qt.hsla(h, Math.min(0.3, g.hslSaturation), 0.95, 1) : Theme.goal.light ? Qt.color("#17171b") : Qt.rgba(g.r, g.g, g.b, 1); }
    // Contrast that nine tenths of the background reach
    function worst(px: var, isDark: bool, a: real): real {
        const ink = isDark ? luminance(0.086, 0.086, 0.1) : luminance(0.957, 0.957, 0.96), t = tint(isDark);
        const out = px.map(p => contrast(ink, luminance(p[0] + (t.r - p[0]) * a, p[1] + (t.g - p[1]) * a, p[2] + (t.b - p[2]) * a))).sort((x, y) => x - y);
        return out[Math.floor(out.length * 0.1)];
    }
    function judge(d: var): void {
        const px = [], mean = [0, 0, 0];
        for (let i = 0; i < d.length; i += 4) { if (d[i + 3] < 128) continue; const p = [d[i] / 255, d[i + 1] / 255, d[i + 2] / 255]; px.push(p); for (let k = 0; k < 3; k++) mean[k] += p[k]; }
        const n = px.length; if (n < 32) return;
        for (let k = 0; k < 3; k++) mean[k] /= n;
        const bare = [worst(px, false, 0), worst(px, true, 0)];
        // Stay with what is shown unless the other is clearly better, so nothing flickers
        const turn = bare[dark ? 0 : 1] > bare[dark ? 1 : 0] * 1.25;
        let isDark = turn ? !dark : dark;
        // The app's own buttons or text behind the icons: readable by contrast, but a muddle
        const lum = px.map(p => luminance(p[0], p[1], p[2])), mid = [...lum].sort((x, y) => x - y)[n >> 1];
        const clutter = lum.filter(l => contrast(l, mid) > 1.5).length / n, busy = clutter > (glass > 0 ? 0.006 : 0.012);
        if (!busy && bare[isDark ? 1 : 0] >= (glass > 0 && !turn ? wanted * 1.15 : wanted)) { dark = isDark; glass = 0; return; }
        // Neither will do: glass that suits the average. Hyprland's blur evens out what is behind it.
        const m = [mean], light = worst(m, false, 0), black = worst(m, true, 0);
        if (Math.max(light, black) > Math.min(light, black) * 1.25) isDark = black > light;
        const soft = px.map(p => p.map((v, k) => mean[k] + (v - mean[k]) * 0.4));
        let a = busy ? 0.66 : 0.42;
        while (a < 0.9 && worst(soft, isDark, a) < wanted) a += 0.04;
        dark = isDark;
        if (Math.abs(a - glass) > 0.05) glass = a;
    }

    // A tiny picture of what is behind the icons, kept just outside the bar's surface
    property int empty: 0
    Item {
        id: probe
        width: root.cols; height: root.rows; y: 200; clip: true
        ScreencopyView {
            id: shot
            onHasContentChanged: if (hasContent) arrive.restart()
            captureSource: root.toplevel
            x: -root.area.x * root.scaled; y: -root.area.y * root.scaled
            width: root.screenSize.width * root.scaled; height: root.screenSize.height * root.scaled
        }
    }
    Canvas {
        id: reader
        width: root.cols; height: root.rows; y: 220
        renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        property url picture
        property var keep: null // the grab must live until it is read
        onImageLoaded: requestPaint()
        onPaint: {
            if (picture == "" || !isImageLoaded(picture)) return;
            const c = getContext("2d");
            c.clearRect(0, 0, width, height);
            c.drawImage(picture, 0, 0, width, height);
            const d = c.getImageData(0, 0, width, height).data;
            unloadImage(picture); picture = ""; keep = null;
            root.judge(d);
        }
    }
    function look(): void {
        if (!toplevel || reader.picture != "") return;
        // A aether-capture ends if the window changes size during it, so an empty one is started again
        if (!shot.hasContent) { if (++empty >= 2) { empty = 0; shot.captureSource = null; shot.captureSource = Qt.binding(() => root.toplevel); } return; }
        shot.captureFrame(); arrive.restart();
    }
    function read(): void {
        if (!toplevel || !shot.hasContent || reader.picture != "") return;
        probe.grabToImage(r => { reader.keep = r; reader.picture = r.url; reader.loadImage(r.url); reader.requestPaint(); }, Qt.size(cols, rows));
    }
    Timer { id: first; interval: 60; onTriggered: root.look() }
    Timer { id: arrive; interval: 70; onTriggered: root.read() }
    Timer { interval: shot.hasContent ? 500 : 120; repeat: true; running: root.toplevel !== null; onTriggered: root.look() }
}
