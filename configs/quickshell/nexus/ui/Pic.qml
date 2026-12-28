import QtQuick
import Quickshell
import qs.core
// An application's icon: silver, until you select it
Item {
    id: root
    property string icon: ""
    property real size: 24
    property bool lit: false
    readonly property bool coloured: lit || N.conf.look?.icons === "colour"
    implicitWidth: size; implicitHeight: size
    scale: lit ? 1.07 : 1; Behavior on scale { Ease {} }
    Image { id: im; visible: false; width: root.size; height: root.size; sourceSize: Qt.size(root.size * 2, root.size * 2); mipmap: true; asynchronous: true; fillMode: Image.PreserveAspectFit; source: root.icon.startsWith("/") ? "file://" + root.icon : root.icon ? Quickshell.iconPath(root.icon, "application-x-executable") : "" }
    ShaderEffect { anchors.fill: parent; opacity: im.status === Image.Ready ? 1 : 0; Behavior on opacity { Ease { duration: C.quick } } property variant src: im; property real tone: root.coloured ? 1 : 0; property real lift: root.lit ? 1.08 : root.coloured ? 1 : 0.9; Behavior on tone { Ease {} } Behavior on lift { Ease {} } fragmentShader: Qt.resolvedUrl("../fx/silver.frag.qsb") }
}
