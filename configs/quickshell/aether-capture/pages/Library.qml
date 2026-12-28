import QtQuick
import Quickshell
import qs.core
import qs.ui
Item {
    id: root
    property string kind: ""
    property string tag: ""
    property string collection: ""
    property string sort: ""
    property var rows: []
    property int total: 0
    property var facts: ({ kinds: {}, collections: [], tags: [] })
    property var sel: []            // ids
    property var one: null          // details of the last chosen
    property var twins: null
    readonly property bool grid: (S.conf.view ?? "grid") === "grid"
    readonly property real side: one ? 316 : 0
    function query(off: int): var { return { do: "list", q: find.text, kind, tag, collection, sort, limit: 120, offset: off, ids: twins ? [...twins.flat(), 0] : undefined }; }
    function load(): void { const n = Math.max(120, rows.length); S.ask(Object.assign(query(0), { limit: Math.min(500, n) }), (d, e) => { if (d) { rows = d.rows; total = d.total; } else S.say(e, true); }); S.ask({ do: "facts" }, d => { if (d) facts = d; }); if (one) details(one.id); }
    function more(): void { if (rows.length < total && !busy) { busy = true; S.ask(query(rows.length), d => { busy = false; if (d) rows = [...rows, ...d.rows.filter(r => !rows.some(o => o.id === r.id))]; }); } }
    property bool busy: false
    function details(id: int): void { S.ask({ do: "get", id }, d => { one = d ?? null; if (!d) sel = []; }); }
    function choose(r: var, add: bool): void { if (add) { sel = sel.includes(r.id) ? sel.filter(i => i !== r.id) : [...sel, r.id]; } else sel = [r.id]; if (sel.length) details(sel[sel.length - 1]); else one = null; }
    function open(r: var): void { if (!r.gone) Nav.go(r.kind === "shot" ? "editor" : "clip", r.id); }
    function remove(): void { const l = sel; if (l.length) S.confirm({ title: l.length === 1 ? "Move this aether-capture to the trash?" : "Move " + l.length + " aether-captures to the trash?", text: "You can bring the files back from the trash. Tags and notes are lost.", yes: "Move to trash", danger: true }, () => S.go({ do: "delete", ids: l }, () => { sel = []; one = null; })); }
    onKindChanged: fresh(); onTagChanged: fresh(); onCollectionChanged: fresh(); onSortChanged: fresh(); onTwinsChanged: fresh()
    function fresh(): void { rows = []; load(); }
    Component.onCompleted: { load(); if (Nav.id) { sel = [Nav.id]; details(Nav.id); } }
    Connections { target: S; function onRevChanged() { root.load(); } }
    Connections { target: Nav; function onIdChanged() { if (Nav.page === "library" && Nav.id) { root.sel = [Nav.id]; root.details(Nav.id); } } }
    focus: true; Keys.onDeletePressed: remove(); Keys.onReturnPressed: if (one) open(one); Keys.onPressed: e => { if (!(e.modifiers & Qt.ControlModifier)) return; if (e.key === Qt.Key_F) find.take(); else if (e.key === Qt.Key_C && one) S.go({ do: "copy", id: one.id }, () => S.say("Copied")); else if (e.key === Qt.Key_A) sel = rows.map(r => r.id); }

    Item { id: top; x: 28; y: 14; width: parent.width - 46 - root.side; height: 104
        Head { title: "Library"; sub: root.total + (root.total === 1 ? " aether-capture" : " aether-captures") + (root.twins ? ", look the same" : "")
            Input { id: find; width: Math.min(280, top.width * 0.32); icon: "search"; hint: "Name, program, tag or text inside"; onEdited: root.fresh() }
            Btn { icon: "copy"; tip: "Pictures that look the same"; on: root.twins !== null; onClicked: if (root.twins) root.twins = null; else S.go({ do: "twins" }, d => { if (d.length) root.twins = d; else S.say("No two pictures look the same"); }) }
            Btn { icon: root.grid ? "list" : "layout-grid"; tip: root.grid ? "As a list" : "As a grid"; onClicked: S.set("view", root.grid ? "list" : "grid") } }
        Row { y: 64; spacing: 8
            Pick { options: [["", "All"], ["shot", "Screenshots"], ["record", "Recordings"], ["gif", "GIFs"], ...(root.facts.kinds.audio ? [["audio", "Sound"]] : []), ["edited", "Edited"], ["fav", "Favourites"]]; value: root.kind; onPicked: v => root.kind = v }
            Drop { visible: root.facts.collections.length > 0; width: 150; options: [["", "All collections"], ...root.facts.collections.map(c => [c, c])]; value: root.collection; onPicked: v => root.collection = v }
            Drop { visible: root.facts.tags.length > 0; width: 120; options: [["", "All tags"], ...root.facts.tags.map(c => [c, c])]; value: root.tag; onPicked: v => root.tag = v }
            Drop { width: 130; options: [["", "Newest first"], ["old", "Oldest first"], ["name", "By name"], ["large", "Largest first"], ["long", "Longest first"]]; value: root.sort; onPicked: v => root.sort = v }
            Btn { visible: root.sel.length > 1; tall: 30; danger: true; icon: "trash-2"; text: "Delete " + root.sel.length; onClicked: root.remove() } } }

    ListView {
        id: list; x: 28; y: 126; width: parent.width - x - root.side - 14; height: parent.height - y; clip: true; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 500; bottomMargin: 20; reuseItems: false
        readonly property int cols: Math.max(2, Math.floor((width + 6) / 226)); readonly property real cell: (width - 14 - 14 * (cols - 1)) / cols
        // Rows of tiles under the day they belong to; only what is on screen is built
        model: { const out = [], dated = root.sort === "" || root.sort === "old"; let day = null, line = null; for (const r of root.rows) { const d = dated ? O.day(r.created) : ""; if (d !== day) { day = d; if (d) out.push({ day: d }); line = null; } if (!root.grid) { out.push({ row: [r] }); continue; } if (!line || line.length >= cols) { line = []; out.push({ row: line }); } line.push(r); } return out; }
        onAtYEndChanged: if (atYEnd) root.more()
        delegate: Item { id: ro; required property var modelData; width: list.width - 14; height: modelData.day ? 40 : root.grid ? list.cell * 0.62 + 54 : 52
            T { visible: !!ro.modelData.day; y: 10; height: 20; text: ro.modelData.day ?? ""; font.weight: Font.DemiBold; color: O.dim }
            Row { visible: root.grid; spacing: 14; Repeater { model: root.grid ? ro.modelData.row ?? [] : []; Tile { required property var modelData; of: modelData; width: list.cell; height: list.cell * 0.62 + 40; on: root.sel.includes(modelData.id); onChosen: add => root.choose(modelData, add); onOpened: root.open(modelData); onMenu: { root.choose(modelData, false); } } } }
            Loader { active: !root.grid && !!ro.modelData.row; width: parent.width; height: 48; sourceComponent: Rectangle { readonly property var r: ro.modelData.row[0]; radius: 12; color: root.sel.includes(r.id) ? O.acc_(0.14) : O.ink_(lm.containsMouse ? 0.07 : 0.025)
                Thumb { x: 6; y: 6; width: 58; height: 36; of: parent.r; clip: true } T { x: 78; width: parent.width * 0.42; height: parent.height; text: O.base(parent.r.path); font.pixelSize: 12 } N { x: 78 + parent.width * 0.44; height: parent.height; text: parent.r.w ? parent.r.w + " × " + parent.r.h : "" } N { x: 78 + parent.width * 0.6; height: parent.height; text: parent.r.duration ? O.secs(parent.r.duration) : parent.r.app } N { anchors { right: parent.right; rightMargin: 110 } height: parent.height; text: O.bytes(parent.r.size) } N { anchors { right: parent.right; rightMargin: 14 } height: parent.height; text: O.when(parent.r.created) }
                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; onClicked: e => root.choose(parent.r, !!(e.modifiers & Qt.ControlModifier)); onDoubleClicked: root.open(parent.r) } } } } }
    Bar { parent: root; of: list; anchors.right: undefined; x: list.x + list.width - 8; y: list.y; height: list.height - 10 }
    Column { visible: root.rows.length === 0; x: list.x; width: list.width; y: parent.height * 0.42; spacing: 8; L { anchors.horizontalCenter: parent.horizontalCenter; name: "images"; size: 30; color: O.faint } T { anchors.horizontalCenter: parent.horizontalCenter; color: O.dim; text: find.text || root.kind || root.tag || root.collection ? "Nothing here matches" : "Nothing aether-captured yet" } }

    // Details
    Rectangle { visible: root.one !== null; anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: root.side; color: O.ink_(0.025); Rectangle { width: 1; height: parent.height; color: O.ink_(0.06) }
        Flickable { id: df; anchors { fill: parent; margins: 18 } contentHeight: dc.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column { id: dc; width: df.width; spacing: 12; readonly property var r: root.one ?? ({}); readonly property bool pic: r.kind === "shot"
                Item { width: 1; height: 22 }
                Rectangle { width: parent.width; height: 168; radius: 12; color: "#0a0c0f"; Thumb { anchors { fill: parent; margins: 4 } fit: true; of: dc.r } MouseArea { anchors.fill: parent; onClicked: root.open(dc.r) } }
                Input { width: parent.width; text: O.base(dc.r.path ?? "").replace(/\.[^.]*$/, ""); onAccepted: S.go({ do: "rename", id: dc.r.id, name: text }, () => S.say("Renamed")) }
                Flow { width: parent.width; spacing: 6
                    Btn { icon: dc.pic ? "pencil-ruler" : "play"; strong: true; text: dc.pic ? "Edit" : "Open"; enabled: !dc.r.gone; onClicked: root.open(dc.r) } Btn { icon: "copy"; tip: dc.pic ? "Copy the picture" : "Copy the file"; enabled: !dc.r.gone; onClicked: S.go({ do: "copy", id: dc.r.id }, () => S.say("Copied")) } Btn { visible: dc.pic || dc.r.kind === "gif"; icon: "pin"; tip: "Pin above all windows"; enabled: !dc.r.gone; onClicked: S.go({ do: "pin", id: dc.r.id }) } Btn { icon: "star"; on: !!dc.r.fav; tip: "Favourite"; onClicked: S.go({ do: "edit", id: dc.r.id, key: "fav", value: !dc.r.fav }) } Btn { icon: "external-link"; tip: "Open with the usual program"; enabled: !dc.r.gone; onClicked: S.go({ do: "open", id: dc.r.id }) } Btn { icon: "folder-open"; tip: "Show in the file manager"; enabled: !dc.r.gone; onClicked: S.go({ do: "reveal", id: dc.r.id }) } Btn { icon: "hash"; tip: "Copy the path"; onClicked: S.go({ do: "copypath", id: dc.r.id }, () => S.say("Path copied")) } Btn { icon: "trash-2"; danger: true; tip: "Move to the trash"; keys: "Del"; onClicked: { root.sel = [dc.r.id]; root.remove(); } } }
                Column { width: parent.width; spacing: 5; Repeater { model: [["Taken", O.when(dc.r.created)], ["Size", dc.r.w ? dc.r.w + " × " + dc.r.h : ""], ["Length", dc.r.duration ? O.secs(dc.r.duration) : ""], ["Rate", dc.r.fps ? dc.r.fps + " fps" : ""], ["File", O.bytes(dc.r.size)], ["Sound", dc.r.audio], ["Program", dc.r.app], ["Kind", dc.r.category], ["Screen", [dc.r.display, dc.r.workspace ? "workspace " + dc.r.workspace : ""].filter(x => x).join(", ")]].filter(x => x[1]); Item { required property var modelData; width: dc.width; height: 17; M { height: 17; text: modelData[0]; color: O.faint } N { x: 74; width: parent.width - 74; height: 17; text: modelData[1]; color: O.ink } } } }
                P { visible: !!dc.r.private; text: "Original of a redacted picture. It still shows what you hid, so its preview is covered here."; color: O.warm }
                Btn { visible: !!dc.r.source; tall: 28; text: "Go to the original"; onClicked: { root.sel = [dc.r.parent]; root.details(dc.r.parent); } }
                Column { width: parent.width; spacing: 6; M { text: "Collection"; color: O.faint } Input { width: parent.width; icon: "folder"; hint: "None"; text: dc.r.collection ?? ""; onAccepted: S.go({ do: "edit", id: dc.r.id, key: "collection", value: text }) } M { text: "Tags, separated by commas"; color: O.faint } Input { width: parent.width; icon: "tag"; hint: "None"; text: (dc.r.tags ?? []).join(", "); onAccepted: S.go({ do: "edit", id: dc.r.id, key: "tags", value: text.split(",") }) } M { text: "Folder"; color: O.faint } Input { width: parent.width; aether: true; text: (dc.r.path ?? "").replace(/\/[^/]*$/, ""); most: 400; onAccepted: S.go({ do: "move", id: dc.r.id, dir: text }, () => S.say("Moved")) } }
                Column { visible: dc.pic; width: parent.width; spacing: 6; Item { width: parent.width; height: 28; M { height: 28; text: "Text and codes in the picture"; color: O.faint } Row { anchors.right: parent.right; spacing: 6; Btn { visible: !!dc.r.ocr; tall: 28; icon: "copy"; tip: "Copy the text"; onClicked: S.go({ do: "copytext", text: dc.r.ocr }, () => S.say("Text copied")) } Btn { tall: 28; icon: "scan-text"; tip: "Read now"; onClicked: S.go({ do: "ocr", id: dc.r.id }, d => S.say(d.text || d.codes.length ? "Read" : "No text found")) } } }
                    TextEdit { visible: !!dc.r.ocr; width: parent.width; readOnly: true; selectByMouse: true; text: dc.r.ocr ?? ""; color: O.dim; selectionColor: O.acc_(0.4); wrapMode: Text.Wrap; textFormat: TextEdit.PlainText; font { family: O.aether; pixelSize: 11 } }
                    Repeater { model: (dc.r.codes ?? "").split("\n").filter(x => x); Btn { required property string modelData; width: dc.width; icon: "qr-code"; text: modelData.length > 34 ? modelData.slice(0, 33) + "…" : modelData; tip: "Copy"; onClicked: S.go({ do: "copytext", text: modelData }, () => S.say("Copied")) } } } } } }
}
