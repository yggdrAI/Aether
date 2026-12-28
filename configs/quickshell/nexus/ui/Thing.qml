import QtQuick
import Quickshell
// A result as a picture, for the shaders: an icon, a symbol, an emoji or a number
Item {
    id: root
    property var it: null
    readonly property alias tex: tex
    readonly property bool glyph: !im.used && it?.kind !== "emoji"
    Item { id: thing; width: 256; height: 256 // only its picture is used
        Image { id: im; readonly property bool used: !!root.it?.img; anchors { fill: parent; margins: 6 } opacity: used ? 1 : 0; mipmap: true; asynchronous: true; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectFit; source: { const i = root.it?.img ?? ""; return i.startsWith("/") ? "file://" + i : i ? Quickshell.iconPath(i, "application-x-executable") : ""; } }
        Text { anchors.fill: parent; opacity: im.used ? 0 : 1; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; color: "white"
            readonly property string k: root.it?.kind ?? ""
            text: k === "sum" ? root.it.title : root.it?.icon ?? ""; fontSizeMode: Text.Fit; minimumPixelSize: 24
            font { family: k === "sum" ? C.display : k === "emoji" ? "Noto Color Emoji" : "Material Symbols Sharp"; pixelSize: k === "sum" ? 150 : k === "emoji" ? 190 : 210; weight: k === "sum" ? Font.DemiBold : Font.Normal; variableAxes: k === "sum" || k === "emoji" ? ({}) : ({ "FILL": 0, "wght": 400, "opsz": 48 }) } } }
    ShaderEffectSource { id: tex; sourceItem: thing; hideSource: true; visible: false; width: 256; height: 256; textureSize: Qt.size(256, 256); mipmap: true; smooth: true }
}
