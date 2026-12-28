import QtQuick
import qs.components

// Text box. "done" fires on Enter or when focus leaves, if the text changed.
Rectangle {
    id: root
    property string text
    property string hint
    property string icon
    property bool bare: false   // no box until used, for names that can be edited in place
    property bool bad: false
    property alias input: input
    property alias current: input.text
    signal done(string text)
    implicitHeight: 32; implicitWidth: 160; radius: 9
    color: bare && !input.activeFocus && !hover.hovered ? "transparent" : Theme.surface
    border { width: 1; color: bad ? Theme.red : input.activeFocus ? Theme.textMuted : bare ? "transparent" : Theme.border }
    HoverHandler { id: hover; cursorShape: Qt.IBeamCursor }
    Icon { id: glyph; x: 9; height: parent.height; visible: root.icon !== ""; name: root.icon; size: 17; color: Theme.textFaint }
    Label { x: input.x; width: input.width; height: parent.height; visible: !input.text; text: root.hint; color: Theme.textFaint; font.pixelSize: input.font.pixelSize }
    TextInput {
        id: input
        x: root.icon ? 32 : 10; width: parent.width - x - 8; height: parent.height
        text: root.text; clip: true; verticalAlignment: TextInput.AlignVCenter; selectByMouse: true; activeFocusOnTab: true
        color: Theme.text; selectionColor: Theme.textMuted; selectedTextColor: Theme.inverse
        font { family: Theme.font; pixelSize: root.bare ? 14 : 13; weight: root.bare ? Font.DemiBold : Font.Medium }
        onEditingFinished: if (text !== root.text) { const t = text; root.done(t); text = Qt.binding(() => root.text); }
        Keys.onEscapePressed: e => { if (text !== root.text) text = Qt.binding(() => root.text); else e.accepted = false; }
    }
}
