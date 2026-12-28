import QtQuick
Row {
    id: root
    property color value
    property var colors: ["#ff5a4f", "#ffa53b", "#ffe066", "#5fd38d", "#5cc8ff", "#7c8cff", "#ff7ad1", "#ffffff", "#0b0d10"]
    signal picked(string c)
    spacing: 6
    Repeater { model: root.colors; Rectangle { id: s; required property string modelData; width: 20; height: 20; radius: 10; color: modelData; border { width: 1; color: O.ink_(0.25) } Rectangle { visible: Qt.colorEqual(root.value, s.color); anchors { fill: parent; margins: -3 } radius: 13; color: "transparent"; border { width: 1.5; color: O.ink } } MouseArea { anchors.fill: parent; onClicked: root.picked(s.modelData) } } }
    Input { width: 84; height: 24; aether: true; most: 7; wait: 600; text: { const h = root.value.toString(); return h.length === 9 ? "#" + h.slice(3) : h; } onEdited: if (/^#[0-9a-fA-F]{6}$/.test(text)) root.picked(text.toLowerCase()) }
}
