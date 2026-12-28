import QtQuick
Rectangle {
    id: root
    property alias text: t.text
    property string hint: ""
    property string icon: ""
    property int most: 200
    property bool aether: false
    property int wait: 160
    readonly property bool active: t.activeFocus
    signal accepted()
    signal edited()
    function take(): void { t.forceActiveFocus(); t.selectAll(); }
    implicitWidth: 220; implicitHeight: 32; radius: 16; color: O.ink_(t.activeFocus ? 0.1 : 0.06); border { width: t.activeFocus ? 1 : 0; color: O.acc_(0.45) }
    L { visible: !!root.icon; x: 12; height: parent.height; name: root.icon; size: 15; color: O.dim }
    TextInput { id: t; x: root.icon ? 36 : 13; width: parent.width - x - 12; height: parent.height; verticalAlignment: TextInput.AlignVCenter; color: O.ink; selectionColor: O.acc_(0.4); clip: true; maximumLength: root.most; activeFocusOnTab: true; font { family: root.aether ? O.aether : O.font; pixelSize: root.aether ? 12 : 13 } onAccepted: { late.stop(); root.edited(); root.accepted(); } onTextEdited: late.restart(); onActiveFocusChanged: if (!activeFocus && late.running) { late.stop(); root.edited(); } Keys.onEscapePressed: e => { focus = false; e.accepted = true; } }
    Timer { id: late; interval: root.wait; onTriggered: root.edited() }
    T { visible: !t.text; x: t.x; width: t.width; height: parent.height; text: root.hint; color: O.faint; font.pixelSize: 12 }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }
}
