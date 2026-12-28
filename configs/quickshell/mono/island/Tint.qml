pragma Singleton
import QtQuick
import qs.components

// The island is obsidian whatever lies behind it, so its colours do not follow the theme
QtObject {
    readonly property color body: Qt.rgba(0.022, 0.024, 0.03, 0.9)
    readonly property color top: Qt.rgba(0.085, 0.093, 0.108, 0.9) // light on the upper part
    readonly property color rim: Qt.rgba(0.62, 0.68, 0.76, 0.5)
    readonly property color edge: Qt.rgba(0.36, 0.39, 0.44, 0.42)
    readonly property color ice: Tone.ice(false)
    readonly property color amber: Tone.amber(false)
    readonly property color red: Tone.red(false)
    function w(a: real): color { return Qt.rgba(1, 1, 1, a); }
    function span(s: real): string { const n = Math.max(0, Math.floor(s)), h = Math.floor(n / 3600), m = Math.floor(n / 60) % 60; return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(n % 60).padStart(2, "0"); }
}
