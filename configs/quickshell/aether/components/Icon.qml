import QtQuick

// Material Symbols glyph, addressed by name ("wifi", "volume_up", ...)
Text {
    property string name
    property int size: 17
    property real fill: 0
    text: name
    color: Theme.text
    font { family: Theme.iconFont; pixelSize: size; variableAxes: ({ "FILL": fill, "wght": 400 }) }
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
    Behavior on color { ColorAnimation { duration: Theme.fast } }
}
