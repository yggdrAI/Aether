import QtQuick
import qs.components
import qs.core
Rectangle {
    id: root
    property string icon: "search"
    property string hint: ""
    property alias words: input.text
    property alias input: input
    signal entered()
    implicitWidth: 260; implicitHeight: 36; radius: 18; color: O.ink_(input.activeFocus ? 0.11 : 0.06); border { width: 1; color: O.ink_(input.activeFocus ? 0.22 : 0) } Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
    Icon { x: 13; height: parent.height; name: root.icon; size: 17; color: O.dim }
    TextInput { id: input; x: 38; width: parent.width - 66; height: parent.height; verticalAlignment: TextInput.AlignVCenter; clip: true; color: O.ink; selectionColor: O.ink_(0.3); selectByMouse: true; font { family: O.font; pixelSize: 13 } onActiveFocusChanged: Nav.typing = activeFocus; Component.onDestruction: if (activeFocus) Nav.typing = false
        Keys.onReturnPressed: root.entered(); Keys.onEnterPressed: root.entered(); Keys.onEscapePressed: e => { if (text) text = ""; else focus = false; } }
    T { visible: !input.text; x: 38; width: parent.width - 50; height: parent.height; text: root.hint; color: O.faint }
    Icon { visible: input.text; anchors { right: parent.right; rightMargin: 11 } height: parent.height; name: "close"; size: 16; color: O.dim; MouseArea { anchors.fill: parent; onClicked: input.text = "" } }
}
