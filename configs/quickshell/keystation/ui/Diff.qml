import QtQuick
import qs.components

// Combinations that differ between two profiles
Column {
    id: root
    property var rows: []
    property string before
    property string after
    spacing: 2
    Item { width: parent.width; height: 24; Label { x: 220; width: (parent.width - 220) / 2; text: root.before; color: Theme.textFaint; font.pixelSize: 11 } Label { x: 220 + (parent.width - 220) / 2; text: root.after; color: Theme.textFaint; font.pixelSize: 11 } }
    Repeater { model: root.rows; Item { id: r; required property var modelData; width: root.width; height: 32; Combo { y: 5; size: 22; caps: [[r.modelData.caps]] }
        Label { x: 220; width: (parent.width - 220) / 2 - 10; height: 32; text: r.modelData.a || "–"; color: r.modelData.a ? Theme.textMuted : Theme.textFaint; font.pixelSize: 12; textFormat: Text.PlainText } Label { x: 220 + (parent.width - 220) / 2; width: (parent.width - 220) / 2; height: 32; text: r.modelData.b || "–"; color: r.modelData.b ? Theme.text : Theme.textFaint; font.pixelSize: 12; textFormat: Text.PlainText } } }
}
