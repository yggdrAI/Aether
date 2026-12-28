import QtQuick
Row { id: root; property var lines: []; spacing: 14; Repeater { model: root.lines; Row { id: l; required property var modelData; spacing: 6; Rectangle { width: 10; height: 2; radius: 1; color: l.modelData[2]; anchors.verticalCenter: parent.verticalCenter } T { text: l.modelData[1]; color: O.dim; font.pixelSize: 11 } } } }
