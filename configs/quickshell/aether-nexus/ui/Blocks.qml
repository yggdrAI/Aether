import QtQuick
import qs.components
import qs.core
// Markdown, already taken apart by the service. Blocks that can run lead to the same confirmation as any command.
Column {
    id: root
    property var model: []         // an array of blocks, or a ListModel with JSON in "j"
    property bool runs: false
    spacing: 9
    Repeater { model: root.model
        Loader { id: ld; required property var model; readonly property var b: model.j !== undefined ? JSON.parse(model.j) : model.modelData; width: root.width
            sourceComponent: b.k === "code" ? code : b.k === "table" ? table : b.k === "hr" ? rule : words
            Component { id: words; Item { implicitHeight: t.height + (ld.b.k === "h" ? 6 : 0)
                readonly property real inset: ld.b.k === "li" ? 22 + 18 * (ld.b.in ?? 0) : ld.b.k === "q" ? 14 : 0
                Rectangle { visible: ld.b.k === "q"; width: 2; height: parent.height; radius: 1; color: C.ink_(0.25) }
                T { visible: ld.b.k === "li"; x: parent.inset - 20; y: /\d/.test(ld.b.mark ?? "") ? 0 : -2; width: 18; height: 21; font.pixelSize: 14; text: ld.b.mark && /\d/.test(ld.b.mark) ? ld.b.mark : "•"; color: C.faint; elide: Text.ElideNone }
                TextEdit { id: t; x: parent.inset; y: ld.b.k === "h" ? 6 : 0; width: root.width - x; text: '<span style="line-height:145%">' + ld.b.html + '</span>'; textFormat: TextEdit.RichText; wrapMode: TextEdit.Wrap; readOnly: true; selectByMouse: true; activeFocusOnPress: false; color: ld.b.k === "q" ? C.dim : C.ink; selectionColor: C.ink_(0.28); selectedTextColor: C.ink; font { family: ld.b.k === "h" ? C.display : C.font; pixelSize: ld.b.k === "h" ? (ld.b.n <= 1 ? 19 : ld.b.n === 2 ? 17 : 15) : 14; weight: ld.b.k === "h" ? Font.DemiBold : Font.Normal } onLinkActivated: u => { N.ask("url", { url: u }); N.hide(); }
                    HoverHandler { cursorShape: t.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor } } } }
            Component { id: rule; Rectangle { implicitHeight: 1; color: C.line } }
            Component { id: code; Rectangle { id: cb; implicitHeight: 34 + src.height + 12; radius: 8; color: Qt.rgba(0, 0, 0, 0.34); border { width: 1; color: C.ink_(0.08) }
                T { x: 13; height: 34; text: ld.b.lang || "text"; color: C.faint; font.pixelSize: 12 }
                Row { anchors.right: parent.right; anchors.rightMargin: 5; y: 4; spacing: 4
                    Btn { small: true; flat: true; icon: "content_copy"; text: "Copy"; onClicked: { N.ask("copy", { text: ld.b.text }); N.say("Copied", false); } }
                    Btn { visible: root.runs && !!ld.b.run; small: true; icon: "play_arrow"; text: "Run"; onClicked: N.prepare(ld.b.run, "ai") } }
                Flickable { id: src; x: 13; y: 34; width: parent.width - 26; height: ct.implicitHeight; contentWidth: ct.implicitWidth; clip: true; flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds; interactive: contentWidth > width
                    TextEdit { id: ct; text: ld.b.html; textFormat: TextEdit.RichText; wrapMode: TextEdit.NoWrap; readOnly: true; selectByMouse: true; activeFocusOnPress: false; color: C.ink; selectionColor: C.ink_(0.28); selectedTextColor: C.ink; font { family: C.aether; pixelSize: 14 } } } } }
            Component { id: table; Flickable { id: fl; implicitHeight: g.height; contentWidth: g.width; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: contentWidth > width
                readonly property var rows: ld.b.rows; readonly property int n: rows[0]?.length ?? 1
                Column { id: g; Repeater { model: fl.rows; Row { id: rw; required property var modelData; required property int index; Repeater { model: fl.n; Item { id: cell; required property int index; width: Math.max(90, root.width / fl.n); height: Math.max(31, ce.implicitHeight + 13); Text { id: ce; width: parent.width - 14; y: 6; text: rw.modelData[cell.index] ?? ""; textFormat: Text.StyledText; wrapMode: Text.Wrap; color: rw.index ? C.ink : C.dim; font { family: C.font; pixelSize: 13; weight: rw.index ? Font.Normal : Font.DemiBold } } Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: C.line } } } } } } } }
        }
    }
}
