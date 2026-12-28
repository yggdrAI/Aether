import QtQuick
// For layer.effect: soft ends
ShaderEffect { property variant source; property real from: 0; property real to: 0; property real side: 0; readonly property real along: side ? width : height; Behavior on from { Ease {} } Behavior on to { Ease {} } fragmentShader: Qt.resolvedUrl("../fx/fade.frag.qsb") }
