pragma Singleton
import QtQuick
import qs.components
import qs.core

// Aether: always dark, white on black glass. The light in it is a pale ice; amber and red are kept for heat and faults.
QtObject {
    id: root
    readonly property bool aether: D.conf.aether ?? false
    readonly property color ink: "#f3f6f9"
    readonly property color glow: aether ? "#f3f6f9" : D.conf.accent ?? "#bcd6ff"
    readonly property color acc: Qt.tint(ink, Qt.alpha(glow, 0.55))
    readonly property color ice: aether ? "#aab2bd" : "#a9bdd6"
    readonly property color steel: "#7f8b9b"
    readonly property color warm: "#ffa35c"
    readonly property color hot: "#ff5644"
    readonly property color dim: ink_(0.68)
    readonly property color faint: ink_(0.46)
    readonly property color line: ink_(0.085)
    readonly property color well: ink_(0.055)
    readonly property color black: "#07090b"
    readonly property string font: "Inter"
    readonly property string display: "Inter Display"
    readonly property string num: "Inter"
    readonly property bool still: D.motion <= 0 || !Theme.motionOn || Theme.reduced
    function ink_(a: real): color { return Qt.rgba(0.953, 0.965, 0.976, a); }
    function acc_(a: real): color { return Qt.alpha(acc, a); }
    // White until it gets close to its limit
    function heat(t: var, limit: real): color { return t === null || t === undefined ? faint : t >= limit ? hot : t >= limit - 10 ? warm : ink; }
    function live(t: var, limit: real): color { return t === null || t === undefined ? faint : t >= limit ? hot : t >= limit - 10 ? warm : acc; }
    function state(s: string): color { return ({ healthy: acc, info: ice, warning: warm, critical: hot })[s] ?? faint; }
    function bytes(b: var, rate: bool): string { if (b === null || b === undefined) return "–"; const u = ["B", "kB", "MB", "GB", "TB"]; let i = 0; while (b >= 1000 && i < 4) { b /= 1000; i++; } return (b >= 100 || i === 0 ? b.toFixed(0) : b.toFixed(1)) + " " + u[i] + (rate ? "/s" : ""); }
    // Memory is counted in powers of two and says so: 1 GiB is 1024 MiB
    function gib(b: var): string { return b === null || b === undefined ? "–" : (b / 1073741824).toFixed(1); }
    function mem(b: var): string { return b === null || b === undefined ? "–" : b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GiB" : (b / 1048576).toFixed(b < 10485760 ? 1 : 0) + " MiB"; }
    function n(v: var, d: int): string { return v === null || v === undefined ? "–" : Number(v).toFixed(d); }
    function time(h: real): string { const m = Math.round(h * 60); return m >= 60 ? Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0") + " min" : m + " min"; }
    function secs(s: real): string { s = Math.max(0, Math.round(s)); return s >= 3600 ? Math.floor(s / 3600) + ":" + String(Math.floor(s % 3600 / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") : Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
    function when(t: var): string { if (!t) return "–"; const d = new Date(t * 1000), now = new Date(); return Qt.formatDateTime(d, d.toDateString() === now.toDateString() ? "HH:mm" : "d MMM, HH:mm"); }
}
