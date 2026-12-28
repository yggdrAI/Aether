import QtQuick
import qs.components

// Key combinations as keys. caps: [ alternative: [ press: [ key, ... ], ... ], ... ]
Row {
    id: root
    property var caps: []
    property real size: 24
    property int most: 2
    property bool faint: false
    spacing: size * 0.3
    Repeater {
        model: root.caps.slice(0, root.most)
        Row {
            id: alt
            required property var modelData
            required property int index
            spacing: root.size * 0.3
            Label { visible: alt.index > 0; height: root.size; text: "or"; color: Theme.textFaint; font.pixelSize: Math.max(10, root.size * 0.42) }
            Repeater {
                model: alt.modelData
                Row {
                    id: press
                    required property var modelData
                    required property int index
                    spacing: root.size * 0.16
                    Label { visible: press.index > 0; height: root.size; rightPadding: 3; text: "then"; color: Theme.textFaint; font.pixelSize: Math.max(10, root.size * 0.42) }
                    Repeater { model: press.modelData; KeyCap { required property string modelData; text: modelData; size: root.size; faint: root.faint } }
                }
            }
        }
    }
    Label { visible: root.caps.length > root.most; height: root.size; text: "+" + (root.caps.length - root.most); color: Theme.textFaint; font.pixelSize: 11 }
}
