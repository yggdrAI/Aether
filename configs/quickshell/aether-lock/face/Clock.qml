import QtQuick
import Quickshell
import qs.components

// Large clock. A digit that changes slides up and the next one follows.
Column {
    id: root
    property color ink
    property real side: 0 // -1 left, 0 middle, 1 right
    property real unit: 1
    readonly property var c: Look.c.clock
    readonly property real size: c.size * unit
    readonly property string time: { const d = clock.date, h = d.getHours(); const p = n => String(n).padStart(2, "0"); return (c.h12 ? String(h % 12 || 12) : p(h)) + ":" + p(d.getMinutes()) + (c.seconds ? ":" + p(d.getSeconds()) : ""); }
    spacing: size * 0.02
    SystemClock { id: clock; precision: root.c.seconds ? SystemClock.Seconds : SystemClock.Minutes }

    component Glyph: Text { width: parent.advance; height: parent.height; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; color: root.ink; renderType: Text.CurveRendering; font { family: root.c.font; pixelSize: root.size; weight: root.c.weight; features: root.c.seconds ? ({ "tnum": 1, "case": 1 }) : ({ "case": 1 }) } }
    component Digit: Item {
        readonly property real advance: ruler.advanceWidth
        id: cell
        property string ch
        property string now: ""
        property string was: ""
        property real t: 1
        onChChanged: { was = now; now = ch; if (was && Look.moves) slide.restart(); else t = 1; }
        Component.onCompleted: now = ch
        width: ruler.advanceWidth + root.c.spacing * root.unit; height: root.size * 1.02
        Behavior on width { enabled: cell.was !== "" && Look.moves; NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        TextMetrics { id: ruler; font { family: root.c.font; pixelSize: root.size; weight: root.c.weight; features: front.font.features } text: root.c.seconds && /[0-9]/.test(cell.ch) ? "0" : cell.ch }
        NumberAnimation { id: slide; target: cell; property: "t"; from: 0; to: 1; duration: 420; easing.type: Easing.OutQuint }
        Glyph { id: front; text: cell.now; y: (1 - cell.t) * root.size * 0.22; opacity: cell.t }
        Glyph { text: cell.was; visible: cell.t < 1; y: -cell.t * root.size * 0.22; opacity: 1 - cell.t }
    }
    Item {
        anchors { left: root.side < 0 ? parent.left : undefined; right: root.side > 0 ? parent.right : undefined; horizontalCenter: root.side === 0 ? parent.horizontalCenter : undefined }
        width: digits.width; height: digits.height
        Row { id: digits; Repeater { model: root.time.length; Digit { required property int index; ch: root.time[index] ?? "" } } }
        Text { visible: root.c.h12; anchors { left: digits.right; leftMargin: root.size * 0.08; baseline: digits.bottom; baselineOffset: -root.size * 0.24 } text: clock.hours < 12 ? "AM" : "PM"; color: root.ink; opacity: 0.8; font { family: root.c.font; pixelSize: root.size * 0.18; weight: Font.DemiBold } }
    }
    Text {
        anchors { left: root.side < 0 ? parent.left : undefined; right: root.side > 0 ? parent.right : undefined; leftMargin: root.size * 0.05; rightMargin: root.size * 0.05; horizontalCenter: root.side === 0 ? parent.horizontalCenter : undefined }
        visible: root.c.date || root.c.day
        text: [root.c.day ? Qt.formatDate(clock.date, "dddd") : "", root.c.date ? Qt.formatDate(clock.date, "d MMMM") : ""].filter(s => s).join(", ")
        color: root.ink; opacity: 0.88
        font { family: Theme.font; pixelSize: Math.max(15, root.size * 0.155); weight: Font.Medium }
    }
}
