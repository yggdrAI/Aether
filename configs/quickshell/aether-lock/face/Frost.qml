import QtQuick
import qs.components

ShaderEffect {
    id: root
    required property var face
    property real radius: 20
    property var look: Theme.material("lock", face.under(root), face.light)
    property var src: face.frost
    property real corner: Math.min(Math.min(width, height) / 2, radius * Theme.knob("lock", "radius") / 24)
    property vector2d area: Qt.vector2d(width, height)
    property vector4d region: { face.width; x; y; parent?.x; parent?.y; face.settled; const p = root.mapToItem(face, 0, 0); return Qt.vector4d(p.x / face.width, p.y / face.height, width / face.width, height / face.height); }
    property color fill: look.fill
    property color rim: look.rim
    property color edge: look.edge
    property real shine: look.sheen.a * (face.light ? 0.3 : 1)
    fragmentShader: Qt.resolvedUrl("frost.frag.qsb")
    Behavior on fill { ColorAnimation { duration: 400 } }
}
