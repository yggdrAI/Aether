pragma Singleton
import QtQuick
import qs.components

// Design tokens. Everything that is a size, a colour, a time or a curve comes from here.
QtObject {
    // Colour: near-black, cool white, and one ice blue for what is active. Warm and hot are warnings.
    readonly property color ink: "#f4f6f9"
    readonly property color ice: "#a9d8f5"
    readonly property color steel: ice
    readonly property color warm: "#ffb072"
    readonly property color hot: "#ff6a58"
    readonly property color good: "#a8cf9a"
    readonly property color dim: ink_(0.72)
    readonly property color faint: ink_(0.56)
    readonly property color line: ink_(0.06)
    readonly property color well: ink_(0.05)
    readonly property color hover: ink_(0.07)
    readonly property color night: "#0b0c0e"
    // Type
    readonly property string font: "Inter"
    readonly property string display: "Inter Display"
    readonly property string mono: "Adwaita Mono"
    readonly property int tiny: 11
    readonly property int small: 12
    readonly property int body: 13
    readonly property int lead: 16
    readonly property int title: 20
    readonly property int search: 24
    // Space
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s5: 24
    // Corners: each one inside another is smaller by the gap between them
    readonly property int rKey: 5
    readonly property int rRow: 9
    readonly property int rPlate: 14
    readonly property int rWindow: 22
    // Glass
    readonly property real thin: 0.80   // density over something dark
    readonly property real thick: 0.93  // over something bright
    readonly property real shade: 0.33
    // Motion: leaves at once, arrives softly
    readonly property int quick: Theme.ms(120)
    readonly property int calm: Theme.ms(210)
    readonly property int slow: Theme.ms(340)
    readonly property var curve: [0.16, 1, 0.3, 1, 1, 1]
    function ink_(a: real): color { return Qt.rgba(0.957, 0.965, 0.976, a); }
    function risk(l: int): color { return l >= 2 ? hot : l === 1 ? warm : dim; }
}
