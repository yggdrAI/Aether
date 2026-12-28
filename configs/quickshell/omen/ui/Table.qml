import QtQuick
import qs.components
// A long list. Only the rows in sight exist, and scrolling hands them on instead of making new ones.
Item {
    id: root
    property var cols: []   // { k, name, w, show: row => text, tone: row => colour, left: bool, tip }
    property var rows: []
    property string sort: ""
    property bool down: true
    property var picked: null
    property var ident: r => r.id
    property int line: 32
    property string empty: "Nothing here"
    property Component lead: null // before the first column, gets `row`
    property real leadWidth: 0
    signal sorted(string k)
    signal chosen(var r)
    signal opened(var r)
    function reveal(i: int): void { if (i < 0) return; const y = i * line; if (y < list.contentY) list.contentY = y; else if (y + line > list.contentY + list.height) list.contentY = y + line - list.height; }
    function move(n: int): void { if (!rows.length) return; const i = rows.findIndex(r => ident(r) === picked), j = Math.max(0, Math.min(rows.length - 1, i < 0 ? 0 : i + n)); chosen(rows[j]); reveal(j); }
    readonly property real fixed: cols.reduce((s, c) => s + (c.w || 0), 0)
    function wide(c: var): real { return c.w || Math.max(130, width - 14 - fixed); }
    activeFocusOnTab: true
    Keys.onUpPressed: move(-1)
    Keys.onDownPressed: move(1)
    Keys.onPressed: e => { if (e.key === Qt.Key_PageDown) { move(15); e.accepted = true; } else if (e.key === Qt.Key_PageUp) { move(-15); e.accepted = true; } else if (e.key === Qt.Key_Return) { const r = rows.find(r => ident(r) === picked); if (r) opened(r); e.accepted = true; } }
    clip: true
    Row { id: head; x: 0; height: 28; Repeater { model: root.cols; Item { id: h; required property var modelData; required property int index; width: root.wide(modelData); height: 28
        T { x: h.modelData.left ? 10 : 0; width: parent.width - 10; height: 28; horizontalAlignment: h.modelData.left ? Text.AlignLeft : Text.AlignRight; text: h.modelData.name + (root.sort === h.modelData.k ? (root.down ? "  ↓" : "  ↑") : ""); color: root.sort === h.modelData.k ? O.ink : hh.containsMouse ? O.ink : O.faint; font { pixelSize: 11; weight: Font.DemiBold } }
        MouseArea { id: hh; anchors.fill: parent; hoverEnabled: true; onClicked: root.sorted(h.modelData.k) } } } }
    Rectangle { y: 28; width: parent.width; height: 1; color: O.line }
    Flickable {
        id: list
        y: 29; width: parent.width; height: parent.height - 29; clip: true; boundsBehavior: Flickable.StopAtBounds; contentHeight: root.rows.length * root.line
        onContentHeightChanged: returnToBounds()
        readonly property int first: Math.floor(contentY / root.line)
        readonly property int pool: Math.ceil(height / root.line) + 1
        Repeater {
            model: list.pool
            Rectangle {
                id: d
                required property int index
                readonly property int at: list.first + ((index - list.first) % list.pool + list.pool) % list.pool
                readonly property var row: root.rows[at] ?? null
                readonly property bool on: row !== null && root.picked !== null && root.ident(row) === root.picked
                visible: row !== null; y: at * root.line; width: list.width - 10; height: root.line; radius: 10; color: on ? O.ink_(0.12) : hm.containsMouse ? O.ink_(0.055) : "transparent"
                Loader { active: !!root.lead && d.row !== null; sourceComponent: root.lead; property var row: d.row; height: root.line; width: root.leadWidth; z: 2 }
                Row { Repeater { model: root.cols; T { required property var modelData; required property int index; x: 0; width: root.wide(modelData); leftPadding: modelData.left ? 10 + (index === 0 ? root.leadWidth + (d.row?.deep ?? 0) * 16 : 0) : 0; rightPadding: modelData.left ? 0 : 10; height: root.line; horizontalAlignment: modelData.left ? Text.AlignLeft : Text.AlignRight; text: d.row ? modelData.show(d.row) : ""; color: d.row && modelData.tone ? modelData.tone(d.row) : text === "N/A" || text === "–" ? O.faint : index === 0 ? O.ink : O.dim; font { family: O.font; pixelSize: 12; weight: Font.Medium; features: ({ "tnum": 1 }) } } } }
                MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.forceActiveFocus(); root.chosen(d.row); } onDoubleClicked: root.opened(d.row) }
            }
        }
        Bar { parent: list; of: list; z: 5 }
    }
    T { visible: !root.rows.length; anchors.centerIn: parent; text: root.empty; color: O.faint }
}
