import QtQuick
import qs.components

// Small label: where something comes from, or a state
Rectangle {
    property alias text: t.text
    property color tint: Theme.textMuted
    property bool strong: false
    implicitWidth: t.implicitWidth + 14; implicitHeight: 20; radius: 7
    color: strong ? Qt.alpha(tint, 0.2) : Theme.surface; border { width: 1; color: strong ? Qt.alpha(tint, 0.4) : Theme.border }
    Label { id: t; anchors.centerIn: parent; font.pixelSize: 11; color: parent.strong ? parent.tint : Theme.textMuted }
}
