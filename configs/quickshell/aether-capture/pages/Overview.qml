import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    property var recent: []
    property var facts: ({})
    leftMargin: 28; rightMargin: 18; topMargin: 14
    function load(): void { S.ask({ do: "list", limit: 8 }, d => { if (d) recent = d.rows; }); S.ask({ do: "facts" }, d => { if (d) { facts = d; S.room = d.free; } }); }
    Component.onCompleted: load()
    Connections { target: S; function onRevChanged() { root.load(); } }
    component Act: Rectangle { id: a; property string icon; property string name; property string hint; property string keys; property bool red: false; signal go(); width: root.part(4); height: 104; radius: 18; color: O.ink_(am.containsMouse ? 0.09 : 0.045); border { width: 1; color: O.ink_(0.06) } Behavior on color { ColorAnimation { duration: O.ms(140) } } scale: am.pressed ? 0.98 : 1; Behavior on scale { NumberAnimation { duration: O.ms(110) } }
        L { x: 18; y: 18; name: a.icon; size: 22; color: a.red ? O.hot : O.acc } T { x: 18; y: 52; width: parent.width - 30; text: a.name; font { pixelSize: 14; weight: Font.DemiBold } } M { x: 18; y: 73; width: parent.width - 30; text: a.hint; color: O.faint } N { anchors { right: parent.right; rightMargin: 14 } y: 20; text: a.keys; color: O.faint; font.pixelSize: 10 } MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: a.go() } }
    Head { title: "Overview"; sub: S.phase === "recording" ? "Recording now" : "Ready" }
    Flow { width: parent.width; spacing: 14
        Act { icon: "crop"; name: "Area"; hint: "Drag, or click a window"; keys: "Print"; onGo: S.go({ do: "shot", mode: "region", delay: 0 }) }
        Act { icon: "monitor"; name: "Whole screen"; hint: "After " + 1 + " second, so this window can move"; keys: "Super+Print"; onGo: S.go({ do: "shot", mode: "full", delay: 1 }) }
        Act { icon: S.busy ? "circle-stop" : "video"; red: true; name: S.busy ? "Stop recording" : "Record the screen"; hint: S.busy ? O.secs(S.elapsed) : (S.conf.system ? "With system sound" : "Without system sound") + (S.conf.mic ? " and microphone" : ""); keys: "Ctrl+Print"; onGo: S.go({ do: "toggle" }) }
        Act { icon: "scan-text"; name: "Read text or code"; hint: "From any area, to the clipboard"; onGo: S.go({ do: "text" }) } }
    Item { width: 1; height: 4 }
    Item { width: parent.width; height: 24; T { height: 24; text: "Recent"; font.weight: Font.DemiBold } Btn { anchors.right: parent.right; tall: 26; bare: true; text: "Library"; onClicked: Nav.go("library") } }
    Flow { width: parent.width; spacing: 14; Repeater { model: root.recent; Tile { required property var modelData; of: modelData; width: root.part(4); height: width * 0.6 + 40; onChosen: Nav.go(modelData.kind === "shot" ? "library" : "clip", modelData.id); onOpened: Nav.go(modelData.kind === "shot" ? "editor" : "clip", modelData.id) } } }
    Column { visible: root.recent.length === 0; width: parent.width; topPadding: 30; spacing: 6; L { anchors.horizontalCenter: parent.horizontalCenter; name: "images"; size: 28; color: O.faint } T { anchors.horizontalCenter: parent.horizontalCenter; color: O.dim; text: "Your aether-captures appear here" } }
}
