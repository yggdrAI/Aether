import QtQuick
import qs.core
import qs.ui
// A longer answer from a plugin
Item {
    id: root
    implicitHeight: Math.min(600, bl.height + 100); function grab(): void { catcher.forceActiveFocus(); } Component.onCompleted: grab()
    Item { id: catcher; Keys.forwardTo: [N.hub] }
    Scroll { width: parent.width; height: parent.height - 56; contentHeight: bl.height + 44; Blocks { id: bl; x: 26; y: 22; width: parent.width - 52; model: N.card?.blocks ?? [] } }
    Btn { anchors { right: parent.right; bottom: parent.bottom; margins: 14 } text: "Back"; key: "Esc"; onClicked: { N.card = null; N.focusField(); } }
}
