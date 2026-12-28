pragma Singleton
import QtQuick
import qs.components
import qs.core
// Aether: always dark, white on black glass, a pale ice as the only colour. Red means: it records.
QtObject {
    readonly property color ink: "#f3f6f9"
    readonly property color glow: S.conf.accent ?? "#bcd6ff"
    readonly property color acc: Qt.tint(ink, Qt.alpha(glow, 0.7))
    readonly property color warm: "#ffa35c"
    readonly property color hot: "#ff5644"
    readonly property color dim: ink_(0.68)
    readonly property color faint: ink_(0.48)
    readonly property color line: ink_(0.085)
    readonly property color black: "#07090b"
    readonly property string font: "Inter"
    readonly property string display: "Inter Display"
    readonly property string aether: jb.status === FontLoader.Ready ? jb.name : "monospace"
    property FontLoader jb: FontLoader { source: Qt.resolvedUrl("../fonts/JetBrainsMono-Medium.ttf") }
    readonly property bool still: (S.conf.motion ?? 1) <= 0 || !Theme.motionOn || Theme.reduced
    function ms(n: real): int { return still ? 1 : Theme.ms(n * (0.4 + 0.6 * (S.conf.motion ?? 1))); }
    function ink_(a: real): color { return Qt.rgba(0.953, 0.965, 0.976, a); }
    function acc_(a: real): color { return Qt.alpha(acc, a); }
    function bytes(b: var): string { if (b === null || b === undefined) return "–"; const u = ["B", "kB", "MB", "GB", "TB"]; let i = 0; while (b >= 1000 && i < 4) { b /= 1000; i++; } return (b >= 100 || i === 0 ? b.toFixed(0) : b.toFixed(1)) + " " + u[i]; }
    function secs(s: real): string { s = Math.max(0, Math.floor(s + 0.001)); const p = n => String(n).padStart(2, "0"); return s >= 3600 ? Math.floor(s / 3600) + ":" + p(Math.floor(s % 3600 / 60)) + ":" + p(s % 60) : p(Math.floor(s / 60)) + ":" + p(s % 60); }
    function when(t: var): string { if (!t) return "–"; const d = new Date(t * 1000), now = new Date(); return Qt.formatDateTime(d, d.toDateString() === now.toDateString() ? "HH:mm" : d.getFullYear() === now.getFullYear() ? "d MMM, HH:mm" : "d MMM yyyy"); }
    function day(t: real): string { const d = new Date(t * 1000), n = new Date(), y = new Date(n.getTime() - 864e5); return d.toDateString() === n.toDateString() ? "Today" : d.toDateString() === y.toDateString() ? "Yesterday" : Qt.formatDateTime(d, d.getFullYear() === n.getFullYear() ? "dddd, d MMMM" : "d MMMM yyyy"); }
    function base(p: string): string { return p.split("/").pop(); }
    function url(p: string): string { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
}
