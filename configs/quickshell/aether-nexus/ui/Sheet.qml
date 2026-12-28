import QtQuick
import qs.core
// A sheet of glass, see fx/glass.frag
ShaderEffect {
    property color tone: C.ink
    property real density: 0.045
    property real corner: C.rPlate
    property real rim: 0.7
    property real sheen: 0
    property real lamp: 0
    property real spin: 0
    property real flash: 0
    property vector2d at: Qt.vector2d(0, 0)
    property color tint: C.ice
    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property vector4d fill: Qt.vector4d(tone.r, tone.g, tone.b, density)
    fragmentShader: Qt.resolvedUrl("../fx/glass.frag.qsb")
}
