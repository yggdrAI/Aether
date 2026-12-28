import QtQuick
import QtQuick.Shapes

// Solid speaker whose three waves light up with the level; a cross when muted
Item {
    id: root
    property real size: 23
    property real level: 0
    property bool muted: false
    property color color: Theme.text
    readonly property bool silent: muted || level < 0.005
    implicitWidth: size; implicitHeight: size

    component Stroke: Shape {
        id: stroke
        property string d
        property bool solid: false
        width: 24; height: 24
        scale: root.size / 24; transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        ShapePath {
            strokeColor: root.color; strokeWidth: stroke.solid ? 1.6 : 1.9
            fillColor: stroke.solid ? root.color : "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: stroke.d }
        }
    }
    Stroke { solid: true; d: "M3 9.4h3.2L10.6 5.6v12.8L6.2 14.6H3z" }
    Stroke { d: "M14.3 9.4a4 4 0 0 1 0 5.2"; opacity: root.silent ? 0 : 1 }
    Stroke { d: "M16.8 7.1a7.2 7.2 0 0 1 0 9.8"; opacity: root.silent ? 0 : root.level > 0.33 ? 1 : 0.3 }
    Stroke { d: "M19.2 4.7a10.4 10.4 0 0 1 0 14.6"; opacity: root.silent ? 0 : root.level > 0.66 ? 1 : 0.3 }
    Stroke { d: "M15.2 9.4l5.2 5.2M20.4 9.4l-5.2 5.2"; opacity: root.silent ? 1 : 0 }
}
