import QtQuick
import qs.core
// The start of a page: one large reading, a few facts, and the part itself in the scene
Item {
    id: root
    property string title
    property string note
    property color noteColor: O.dim
    property var value: null
    property string unit: "%"
    property int digits: 0
    property color color: O.ink
    property string word: ""        // instead of a number
    property var facts: []
    property string view: "all"
    property string sel: ""
    property bool cores: false
    property real holo: 0
    property alias board: b
    readonly property real side: Math.min(300, width * 0.36)
    width: parent?.width ?? 800; height: 372
    Board { id: b; x: root.side - 20; y: -8; width: parent.width - x; height: parent.height + 8; view: root.view; sel: root.sel; cores: root.cores; holo: root.holo; pick: true; quiet: true; onChosen: p => { const g = ({ cpu: ["performance", "cpu"], gpu: ["gpu"], memory: ["memory"], storage: ["storage"], battery: ["battery"], fan1: ["performance", "thermals"], fan2: ["performance", "thermals"] })[p]; if (g && g[0] !== Nav.page) Nav.go(g[0], g[1]); } }
    Column { x: 4; y: 10; width: root.side; spacing: 0
        T { width: parent.width; text: root.title; font { family: O.display; pixelSize: 17; weight: Font.DemiBold } }
        T { width: parent.width; height: 22; text: root.note; color: root.noteColor; font.pixelSize: 12 }
        Item { width: 1; height: 6 }
        Num { visible: root.word === ""; value: root.value; unit: root.unit; digits: root.digits; size: 76; color: root.color }
        T { visible: root.word !== ""; height: 92; text: root.word; font { family: O.display; pixelSize: 46; weight: Font.Light } color: O.dim }
        Item { width: 1; height: 10 }
        Repeater { model: root.facts.length; Fact { required property int index; name: root.facts[index]?.[0] ?? ""; value: root.facts[index]?.[1] ?? "–"; color: root.facts[index]?.[2] ?? O.ink } } }
}
