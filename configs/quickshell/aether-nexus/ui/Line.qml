import QtQuick
import qs.components
import qs.core
// One result
Item {
    id: e
    property int at: 0
    property bool big: false
    readonly property var it: N.items[at] ?? ({ id: "", kind: "", title: "", sub: "", icon: "", img: "", hint: "", fill: null, until: 0 })
    readonly property bool on: at === N.sel
    readonly property bool code: it.kind === "shell" || it.kind === "program"
    readonly property real pic: big ? 30 : 24
    Pic { visible: !!e.it.img; x: C.s3; anchors.verticalCenter: parent.verticalCenter; size: e.pic; icon: e.it.img; lit: e.on }
    Icon { visible: !e.it.img; x: C.s3; width: e.pic; height: parent.height; name: e.it.icon || "chevron_right"; size: e.big ? 24 : 21; color: e.it.kind === "ai" ? C.ice : e.on ? C.ink : C.dim }
    // The best match has its second line below, the others beside
    Hit { id: ti; x: C.s3 * 2 + e.pic; y: two ? 9 : 0; height: two ? 22 : parent.height; readonly property bool two: e.big && !!e.it.sub; width: Math.min(implicitWidth, (e.width - x - 14 - right.width) * (sub.text && !two ? 0.66 : 1)); say: e.it.title.replace(/\s*\n\s*/g, "  "); lit: !!e.it.id; off: ["sum", "ai", "web", "shell"].includes(e.it.kind); font { pixelSize: e.it.kind === "sum" ? C.title : e.big ? C.lead : C.body; family: e.code ? C.aether : e.big ? C.display : C.font } }
    T { id: sub; x: ti.two ? ti.x : ti.x + ti.width + C.s3; y: ti.two ? 31 : 0; width: Math.max(0, e.width - x - right.width - 22); height: ti.two ? 17 : parent.height; text: e.it.sub.replace(/\s*\n\s*/g, "  "); color: C.faint; font.pixelSize: C.small }
    Row { id: right; anchors { right: parent.right; rightMargin: 14 } height: parent.height; spacing: C.s3
        Rectangle { visible: e.it.fill !== null; anchors.verticalCenter: parent.verticalCenter; width: 62; height: 3; radius: 2; color: C.ink_(0.09); Rectangle { width: Math.max(3, parent.width * (e.it.fill ?? 0)); height: 3; radius: 2; color: e.on ? C.ice : C.ink_(0.55); Behavior on width { Ease {} } } }
        T { visible: !!text; height: parent.height; text: e.it.until > 0 ? N.left(e.it.until) : e.it.hint; color: C.faint; font.pixelSize: C.small } }
    MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: m => { if (N.moved(mapToItem(null, m.x, m.y)) && !e.on) { N.touched = true; N.sel = e.at; } }
        onClicked: m => { N.touched = true; N.sel = e.at; if (m.button === Qt.RightButton) N.menu(); else N.run(""); } }
}
