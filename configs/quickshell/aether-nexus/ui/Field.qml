import QtQuick
import qs.core
// A line of text. Saves by itself when it belongs to a setting.
Rectangle {
    id: root
    property string path: ""
    property string hint: ""
    property bool secret: false
    property bool code: false
    property alias text: inp.text
    property alias input: inp
    signal done(string t)
    signal edited(string t)
    implicitWidth: 240; implicitHeight: 34; radius: 7; color: C.ink_(inp.activeFocus ? 0.1 : 0.055); border { width: 1; color: C.ink_(inp.activeFocus ? 0.3 : 0.07) } Behavior on color { ColorAnimation { duration: C.quick } }
    function pull(): void { if (path && !inp.activeFocus) { inp.text = N.at(path) ?? ""; inp.cursorPosition = 0; } }
    function push(): void { if (path && inp.text !== String(N.at(path) ?? "")) N.set(path, inp.text.trim()); done(inp.text); }
    Component.onCompleted: { pull(); inp.cursorPosition = 0; }
    Connections { target: N; enabled: root.path !== ""; function onConfChanged() { root.pull(); } }
    TextInput { id: inp; anchors { fill: parent; leftMargin: 11; rightMargin: 11 } verticalAlignment: TextInput.AlignVCenter; clip: true; color: C.ink; selectionColor: C.ink_(0.25); selectedTextColor: C.ink; selectByMouse: true; echoMode: root.secret ? TextInput.Password : TextInput.Normal; font { family: root.code ? C.aether : C.font; pixelSize: root.code ? 14 : 13 } Keys.forwardTo: [N.hub]; onEditingFinished: root.push(); onTextEdited: root.edited(text)
        T { visible: !inp.text; height: parent.height; width: parent.width; text: root.hint; color: C.faint } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }
}
