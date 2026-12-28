import QtQuick
import qs.components
import qs.core

// The keyboard, with what each key does together with the chosen modifiers
Item {
    id: root
    property var mods: ["super"]
    property string lit: ""            // key that was just pressed
    property bool pick: true
    signal chosen(string key, var item)
    readonly property real unit: (width - 14 * gap) / 15.5
    readonly property real gap: 5
    implicitHeight: 6 * unit * 0.86 + 5 * gap
    readonly property var rows: [
        [["escape", "Esc", 1], ["f1", "F1"], ["f2", "F2"], ["f3", "F3"], ["f4", "F4"], ["f5", "F5"], ["f6", "F6"], ["f7", "F7"], ["f8", "F8"], ["f9", "F9"], ["f10", "F10"], ["f11", "F11"], ["f12", "F12"], ["print", "Print"], ["delete", "Del", 1.5]],
        [["grave", "`"], ["1", "1"], ["2", "2"], ["3", "3"], ["4", "4"], ["5", "5"], ["6", "6"], ["7", "7"], ["8", "8"], ["9", "9"], ["0", "0"], ["minus", "−"], ["equal", "="], ["backspace", "Backspace", 2.5]],
        [["tab", "Tab", 1.6], ["q", "Q"], ["w", "W"], ["e", "E"], ["r", "R"], ["t", "T"], ["y", "Y"], ["u", "U"], ["i", "I"], ["o", "O"], ["p", "P"], ["bracketleft", "["], ["bracketright", "]"], ["backslash", "\\", 1.9]],
        [["", "Caps", 1.9], ["a", "A"], ["s", "S"], ["d", "D"], ["f", "F"], ["g", "G"], ["h", "H"], ["j", "J"], ["k", "K"], ["l", "L"], ["semicolon", ";"], ["apostrophe", "'"], ["return", "Enter", 2.6]],
        [["+shift", "Shift", 2.4], ["z", "Z"], ["x", "X"], ["c", "C"], ["v", "V"], ["b", "B"], ["n", "N"], ["m", "M"], ["comma", ","], ["period", "."], ["slash", "/"], ["prior", "PgUp", 1.05], ["up", "↑", 1], ["next", "PgDn", 1.05]],
        [["+ctrl", "Ctrl", 1.5], ["+super", "Super", 1.5], ["+alt", "Alt", 1.5], ["space", "Space", 6], ["insert", "Ins", 1], ["left", "←", 1.33], ["down", "↓", 1.33], ["right", "→", 1.34]]]
    readonly property var used: {
        const out = {}, want = ["super", "ctrl", "alt", "shift"].filter(m => mods.includes(m)).join("+");
        for (const i of Store.items) if (i.src !== "app" && i.on) for (const alt of i.keys) { const at = alt[0].lastIndexOf("+"); if ((at < 0 ? "" : alt[0].slice(0, at)) === want) { const k = at < 0 ? alt[0] : alt[0].slice(at + 1); if (!out[k]) out[k] = i; } }
        return out;
    }
    function flip(m: string): void { mods = mods.includes(m) ? mods.filter(x => x !== m) : [...mods, m]; }
    Column {
        spacing: root.gap
        Repeater {
            model: root.rows
            Row {
                id: line
                required property var modelData
                readonly property real each: (root.width - (modelData.length - 1) * root.gap) / modelData.reduce((a, k) => a + (k[2] ?? 1), 0)
                spacing: root.gap
                Repeater {
                    model: line.modelData
                    Rectangle {
                        id: key
                        required property var modelData
                        readonly property bool mod: modelData[0].startsWith("+")
                        readonly property bool held: mod && root.mods.includes(modelData[0].slice(1))
                        readonly property var item: mod ? null : root.used[modelData[0]] ?? null
                        readonly property bool now: root.lit !== "" && root.lit === modelData[0]
                        width: line.each * (modelData[2] ?? 1); height: root.unit * 0.86; radius: 9
                        color: held || now ? Theme.text : item ? (tap.containsMouse ? Theme.surfaceActive : Theme.surfaceHover) : tap.containsMouse && root.pick && modelData[0] ? Theme.surface : "transparent"
                        border { width: 1; color: item || mod ? Theme.borderBright : Theme.border }
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Label { x: 7; y: 5; text: key.modelData[1]; font { pixelSize: Math.min(12, root.unit * 0.27); weight: Font.DemiBold } color: key.held || key.now ? Theme.inverse : key.item || key.mod ? Theme.text : Theme.textFaint }
                        Icon { anchors { right: parent.right; bottom: parent.bottom; margins: 6 } visible: !!key.item && !tag.visible; name: key.item ? Store.icons[key.item.cat] ?? "bolt" : ""; size: Math.min(16, root.unit * 0.34); color: key.now ? Theme.inverse : Theme.textMuted }
                        Rectangle { id: tag; visible: !!key.item && (key.item.clash || key.item.problem !== ""); anchors { right: parent.right; bottom: parent.bottom; margins: 7 } width: 7; height: 7; radius: 4; color: Theme.red }
                        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: if (containsMouse) root.over = key; else if (root.over === key) root.over = null
                            onClicked: { if (key.mod) root.flip(key.modelData[0].slice(1)); else if (key.modelData[0] && root.pick) root.chosen(key.modelData[0], key.item); } }
                    }
                }
            }
        }
    }
    property var over: null
    Rectangle {
        readonly property var at: root.over ? root.over.mapToItem(root, root.over.width / 2, 0) : null
        visible: !!root.over && !root.over.mod && root.over.modelData[0] !== "" && (!!root.over.item || root.pick)
        x: at ? Math.max(0, Math.min(root.width - width, at.x - width / 2)) : 0; y: at ? (at.y > 40 ? at.y - height - 6 : at.y + root.unit * 0.86 + 6) : 0; z: 5
        width: tip.implicitWidth + 22; height: 30; radius: 10; color: Qt.rgba(Theme.glass.r, Theme.glass.g, Theme.glass.b, 1); border { width: 1; color: Theme.borderBright }
        Label { id: tip; anchors.centerIn: parent; textFormat: Text.PlainText; text: root.over ? root.over.item?.name ?? "Free. Click to use it" : ""; font.pixelSize: 12 }
    }
}
