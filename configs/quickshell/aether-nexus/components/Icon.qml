import QtQuick
// Material Symbols, thin and sharp
Text {
    property string name
    property int size: 17
    property real fill: 0
    text: name
    color: "#f5f6f8"
    font { family: "Material Symbols Sharp"; pixelSize: size; variableAxes: ({ "FILL": 0, "wght": 250, "opsz": 24 }) }
    renderType: Text.NativeRendering; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
}
