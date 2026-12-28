import QtQuick
import qs.components
// A large reading that glides to its new value
Row {
    id: root
    property var value: null
    property string unit: ""
    property int digits: 0
    property int size: 44
    property color color: O.ink
    readonly property bool has: value !== null && value !== undefined
    readonly property real shown: gl.value
    property Glide gl: Glide { to: root.has ? root.value : 0; least: Math.max(3 * Math.pow(10, -root.digits), Math.abs(to) * 0.04) }
    spacing: Math.max(3, size * 0.05)
    T { id: big; text: root.has ? root.shown.toFixed(root.digits) : "–"; color: root.has ? root.color : O.faint; font { family: O.display; pixelSize: root.size; weight: root.size > 54 ? Font.ExtraLight : root.size > 26 ? Font.Light : Font.Medium; letterSpacing: -root.size * 0.025; features: ({ "tnum": 1 }) } Behavior on color { ColorAnimation { duration: Theme.ms(400) } } }
    T { anchors.baseline: big.baseline; text: root.unit; color: O.dim; font { pixelSize: Math.max(11, root.size * 0.27) } }
}
