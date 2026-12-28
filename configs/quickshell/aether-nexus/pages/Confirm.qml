import QtQuick
import qs.components
import qs.core
import qs.ui
// Shows exactly what will run. Nothing starts without this.
Item {
    id: root
    readonly property var c: N.confirm ?? ({})
    readonly property int level: c.risk?.level ?? 0
    readonly property bool refused: level >= 3 || !c.token
    readonly property bool word: !!c.need
    property bool trust: false
    property bool term: false
    readonly property bool ready: !refused && (!word || typed.text.trim().toLowerCase() === c.need)
    implicitHeight: Math.min(620, col.height + 44 + 62)
    function grab(): void { trust = false; term = !!c.terminal; typed.text = ""; if (word && !refused) typed.input.forceActiveFocus(); else catcher.forceActiveFocus(); }
    function go(): void { if (ready) N.approve(typed.text, trust, c.command && !c.terminal && term ? true : undefined); }
    Component.onCompleted: grab()
    onCChanged: if (N.confirm) grab()
    Item { id: catcher; Keys.forwardTo: [N.hub] }
    Scroll { width: parent.width; height: parent.height - 62; contentHeight: col.height + 44
        Column { id: col; x: 26; y: 24; width: parent.width - 52; spacing: 15
            Row { spacing: 13; Icon { height: 28; name: root.refused ? "block" : root.level >= 2 ? "warning" : root.c.command ? "terminal" : "help"; size: 25; color: C.risk(root.level); fill: root.level >= 2 ? 1 : 0 } T { height: 28; width: col.width - 40; text: root.refused ? "This will not be run" : root.c.title ?? ""; font { family: C.display; pixelSize: 19; weight: Font.Medium } } }
            Rectangle { visible: !!root.c.command; width: parent.width; height: Math.min(210, cmd.height + 24); radius: 8; color: Qt.rgba(0, 0, 0, 0.36); border { width: 1; color: root.level >= 2 ? Qt.alpha(C.hot, 0.4) : C.ink_(0.08) }
                Scroll { anchors { fill: parent; margins: 12 } contentHeight: cmd.height; TextEdit { id: cmd; width: parent.width - 6; text: root.c.command ?? ""; textFormat: TextEdit.PlainText; readOnly: true; selectByMouse: true; activeFocusOnPress: false; wrapMode: TextEdit.WrapAnywhere; color: C.ink; selectionColor: C.ink_(0.28); selectedTextColor: C.ink; font { family: C.aether; pixelSize: 15 } } } }
            Column { visible: rk.count > 0; width: parent.width; spacing: 6; Repeater { id: rk; model: root.c.risk?.why ?? []; Row { required property var modelData; spacing: 10; Rectangle { y: 7; width: 6; height: 6; radius: 3; color: C.risk(modelData.level) } T { width: col.width - 20; text: modelData.text; wrapMode: Text.Wrap; color: modelData.level ? C.ink : C.dim; lineHeight: 1.15 } } } }
            T { visible: !!root.c.command && !root.refused; width: parent.width; text: (root.c.risk?.root ? "Asks for your password in a terminal. " : root.c.terminal ? "Opens in a terminal. " : "") + "Runs in " + (root.c.cwd ?? "") + (root.c.source === "ai" ? ", suggested by the assistant" : root.c.source === "a plugin" ? ", suggested by a plugin" : "") + "."; color: C.faint; wrapMode: Text.Wrap }
            Flip { visible: !!root.c.command && !root.c.terminal && !root.refused; title: "Run it in a terminal"; on: root.term; onFlipped: v => root.term = v }
            Flip { visible: !!root.c.trust && !root.refused; title: "Do not ask again"; note: "Only for exactly this version; a change asks again"; on: root.trust; onFlipped: v => root.trust = v }
            Row { visible: root.word && !root.refused; spacing: 12; T { height: 34; text: "Type \"" + (root.c.need ?? "") + "\" to confirm" } Field { id: typed; width: 150; code: true } }
        } }
    Item { anchors.bottom: parent.bottom; width: parent.width; height: 62; Rectangle { width: parent.width; height: 1; color: C.line }
        T { x: 26; width: 330; height: 62; text: N.note; color: N.noteBad ? C.hot : C.ink }
        Row { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 9
            Btn { visible: !!root.c.command && root.c.source !== "ai"; flat: true; icon: "auto_awesome"; text: "Explain"; onClicked: { const t = root.c.command; N.dropConfirm(); N.goAi("Explain this command, part by part, and say what it changes:\n\n```bash\n" + t + "\n```", []); } }
            Btn { text: root.refused ? "Close" : "Cancel"; key: "Esc"; onClicked: N.dropConfirm() } Btn { visible: !root.refused; enabled: root.ready; strong: true; danger: root.level >= 2; text: root.c.yes ?? "Run"; key: N.pretty(N.conf.keys?.run); onClicked: root.go() } } }
}
