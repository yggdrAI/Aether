import QtQuick
import qs.components
Rectangle {
    id: root
    property alias text: t.text
    property string hint: ""
    property string icon: ""
    property int most: 80
    readonly property bool active: t.activeFocus
    signal accepted()
    signal edited()
    function take(): void { t.forceActiveFocus(); t.selectAll(); }
    implicitWidth: 220; implicitHeight: 32; radius: 16; color: O.ink_(t.activeFocus ? 0.1 : 0.055)
    Icon { visible: !!root.icon; x: 11; height: parent.height; name: root.icon; size: 16; color: O.dim }
    TextInput { id: t; x: root.icon ? 34 : 12; width: parent.width - x - (clear.visible ? 30 : 10); height: parent.height; verticalAlignment: TextInput.AlignVCenter; color: O.ink; selectionColor: O.acc_(0.4); clip: true; maximumLength: root.most; font { family: O.font; pixelSize: 13 } onAccepted: root.accepted(); onTextEdited: late.restart(); Keys.onEscapePressed: e => { if (text) { text = ""; root.edited(); } else { focus = false; } e.accepted = true; } }
    Timer { id: late; interval: 160; onTriggered: root.edited() } // not at every letter
    T { visible: !t.text; x: t.x; width: t.width; height: parent.height; text: root.hint; color: O.faint; font.pixelSize: 12 }
    Icon { id: clear; visible: !!t.text; anchors { right: parent.right; rightMargin: 9 } height: parent.height; name: "close"; size: 15; color: O.dim; MouseArea { anchors.fill: parent; onClicked: { t.text = ""; root.edited(); t.forceActiveFocus(); } } }
}
