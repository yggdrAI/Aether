import QtQuick
import qs.components
import qs.core
import qs.ui

// The conversation. What goes along with a question is shown as chips and can be read before it is sent.
Item {
    id: root
    implicitHeight: 660
    property bool list: false
    property var chats: []
    property var look: null
    function grab(): void { pen.forceActiveFocus(); }
    Component.onCompleted: grab()
    readonly property var kinds: [["system", "System summary", "memory"], ["hyprland", "Hyprland configuration", "grid_view"], ["docs", "Local documentation", "menu_book"], ["logs", "Error log", "bug_report"], ["clipboard", "Clipboard", "content_paste"]]
    readonly property string fits: { if (!N.conf.ai?.suggest) return ""; const t = N.draft.toLowerCase(); return /hypr|keybind|window rule|workspace|monitor|animation/.test(t) ? "hyprland" : /slow|memory|ram|cpu|temperature|hot|battery|my (system|laptop|computer)|hardware/.test(t) ? "system" : /error|fail|crash|broke|log/.test(t) ? "logs" : /man page|manual|option|flag|how (do|to|can)/.test(t) ? "docs" : ""; }
    function name(a: string): string { return kinds.find(k => k[0] === a)?.[1] ?? (a.startsWith("job:") ? "Command output" : a.slice(a.indexOf(":") + 1).split("/").pop()); }
    function flip(a: string): void { N.attach = N.attach.includes(a) ? N.attach.filter(x => x !== a) : N.attach.concat([a]); grab(); }

    Item { width: parent.width; height: 56
        Btn { x: 12; y: 12; flat: true; icon: "arrow_back"; onClicked: { N.view = "search"; N.focusField(); } }
        T { x: 56; height: 56; width: 380; text: "Assistant"; font { family: C.display; pixelSize: 17; weight: Font.Medium } }
        Row { anchors { right: parent.right; rightMargin: 12 } y: 12; spacing: 4
            Btn { flat: true; text: N.ai.model || "Choose a model"; icon: "tune"; onClicked: N.goSettings("ai") }
            Btn { flat: true; icon: "history"; onClicked: { root.list = !root.list; if (root.list) N.ask("ai.chats", {}, c => root.chats = c); root.grab(); } }
            Btn { flat: true; icon: "edit_square"; enabled: !N.writing; onClicked: { root.list = false; N.newChat(); } } }
        Rectangle { y: 55; width: parent.width; height: 1; color: C.line } }

    // No provider yet
    Column { visible: N.known && !N.ai.ready && !N.msgs.count; anchors.horizontalCenter: parent.horizontalCenter; y: 62; width: 460; spacing: 14
        Holo { core: true; bare: true; width: 300; height: 230; anchors.horizontalCenter: parent.horizontalCenter } T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Connect a model first"; font { family: C.display; pixelSize: 20; weight: Font.Medium } }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.25; color: C.dim; text: "Use your own key for Anthropic or OpenAI, or a model that runs on this computer with Ollama. Keys are sealed to this computer." } Btn { anchors.horizontalCenter: parent.horizontalCenter; strong: true; text: "Set up"; onClicked: N.goSettings("ai") } }
    Column { visible: N.ai.ready === true && !N.msgs.count; anchors.horizontalCenter: parent.horizontalCenter; y: 52; width: 520; spacing: 8
        Holo { core: true; bare: true; width: 300; height: 210; anchors.horizontalCenter: parent.horizontalCenter }
        T { width: parent.width; bottomPadding: 10; horizontalAlignment: Text.AlignHCenter; text: "Ask about your system, a command or some code"; font { family: C.display; pixelSize: 20; weight: Font.Medium } }
        Repeater { model: [["Summarize the state of my system", "system", "memory"], ["Check my Hyprland configuration for problems", "hyprland", "grid_view"], ["Explain the errors since the last start", "logs", "bug_report"], ["Write a command that finds the ten largest files in my home folder", "", "terminal"]]
            Rectangle { required property var modelData; width: 520; height: 46; radius: 8; color: C.ink_(sm.containsMouse ? 0.11 : 0.055); Behavior on color { ColorAnimation { duration: C.quick } } Icon { x: 15; height: 46; name: modelData[2]; size: 19; color: C.dim } T { x: 47; width: 460; height: 46; text: modelData[0] } MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (modelData[1] && !N.attach.includes(modelData[1])) N.attach = N.attach.concat([modelData[1]]); N.draft = modelData[0]; root.grab(); } } } } }

    Scroll { id: sc; y: 56; width: parent.width; height: parent.height - 56 - foot.height; contentHeight: talk.height + 40; visible: N.msgs.count > 0
        property bool stick: true; onMovementEnded: stick = contentY >= contentHeight - height - 30; onContentHeightChanged: down(); onHeightChanged: down(); function down(): void { if (stick) contentY = Math.max(0, contentHeight - height); }
        WheelHandler { onWheel: w => { if (w.angleDelta.y > 0) sc.stick = false; w.accepted = false; } }
        Connections { target: N; function onChatChanged() { sc.stick = true; } function onWritingChanged() { if (N.writing) sc.stick = true; } }
        Column { id: talk; x: 28; y: 22; width: parent.width - 56; spacing: 22
            Repeater { model: N.msgs; Item { id: msg; required property bool me; required property string state_; required property string j; required property int index; readonly property var m: JSON.parse(j); readonly property bool live: state_ === "live"; width: talk.width; height: me ? mine.height : theirs.height
                Rectangle { id: mine; visible: msg.me; anchors.right: parent.right; width: Math.min(talk.width * 0.82, Math.max(qt.implicitWidth, tags.implicitWidth) + 30); height: mc.height + 20; radius: 10; color: C.ink_(0.1)
                    Column { id: mc; x: 15; y: 10; width: parent.width - 30; spacing: 7; Text { id: qt; width: Math.min(implicitWidth, talk.width * 0.82 - 30); text: msg.m.text; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: C.ink; lineHeight: 1.2; font { family: C.font; pixelSize: 14 } }
                        Flow { id: tags; visible: msg.m.with.length > 0; width: Math.min(implicitWidth, talk.width * 0.8 - 30); spacing: 6; Repeater { model: msg.m.with; T { required property var modelData; text: "+ " + modelData.label + ", " + modelData.size; color: C.steel; font.pixelSize: 12 } } } } }
                Column { id: theirs; visible: !msg.me; width: parent.width; spacing: 9
                    Blocks { visible: !msg.live; width: parent.width; model: msg.live || msg.me ? [] : msg.m.blocks; runs: true } Blocks { visible: msg.live; width: parent.width; model: msg.live ? N.live : []; runs: false }
                    Row { visible: msg.live && N.live.count === 0; spacing: 5; Repeater { model: 3; Rectangle { required property int index; width: 6; height: 6; radius: 3; color: C.steel; SequentialAnimation on opacity { running: msg.live && N.up; loops: Animation.Infinite; PauseAnimation { duration: index * 140 } NumberAnimation { from: 0.25; to: 1; duration: 260 } NumberAnimation { to: 0.25; duration: 260 } PauseAnimation { duration: 420 - index * 140 } } } } }
                    T { visible: !!msg.m.note; width: parent.width; wrapMode: Text.Wrap; text: msg.m.note; color: msg.state_ === "failed" ? C.hot : C.dim }
                    Row { visible: !msg.live && !!msg.m.text; spacing: 2; Btn { small: true; flat: true; icon: "content_copy"; text: "Copy"; onClicked: { N.ask("copy", { text: msg.m.text }); N.say("Answer copied", false); } } T { height: 26; leftPadding: 8; text: msg.m.model ?? ""; color: C.faint; font.pixelSize: 12 } } }
            } } } }

    // Earlier conversations
    Rectangle { visible: opacity > 0; opacity: root.list ? 1 : 0; Behavior on opacity { NumberAnimation { duration: C.quick } } anchors { right: parent.right; rightMargin: 12 } y: 52; width: 330; height: Math.min(380, Math.max(56, root.chats.length * 42 + 12)); radius: 10; color: "#191b20"; border { width: 1; color: C.ink_(0.15) } z: 5
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        T { visible: !root.chats.length; anchors.centerIn: parent; text: "No conversations yet"; color: C.dim }
        Scroll { anchors { fill: parent; margins: 6 } contentHeight: hc.height; Column { id: hc; width: parent.width; Repeater { model: root.chats; Rectangle { id: h; required property var modelData; width: hc.width; height: 42; radius: 7; color: hh.hovered ? C.ink_(0.1) : "transparent"; HoverHandler { id: hh } MouseArea { anchors.fill: parent; enabled: !N.writing; onClicked: { root.list = false; N.openChat(h.modelData.id, false); root.grab(); } } T { x: 11; width: parent.width - 116; height: 42; text: h.modelData.title } T { visible: !hh.hovered; anchors { right: parent.right; rightMargin: 11 } height: 42; text: h.modelData.ago; color: C.faint; font.pixelSize: 12 }
            Btn { visible: hh.hovered; anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } small: true; flat: true; icon: "delete"; onClicked: N.ask("ai.del", { chat: h.modelData.id }, () => { root.chats = root.chats.filter(c => c.id !== h.modelData.id); if (N.chat === h.modelData.id) { N.writing = false; N.newChat(); } }) } } } } } }

    // Exactly what would be sent along
    Rectangle { visible: root.look !== null; anchors { fill: parent; margins: 14 } radius: 10; color: "#121317"; border { width: 1; color: C.ink_(0.15) } z: 6
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        T { x: 18; height: 48; width: parent.width - 120; text: root.look?.label ?? ""; font { pixelSize: 15; weight: Font.Medium } } T { x: 18; y: 34; text: "This text goes to " + ({ anthropic: "Anthropic", openai: "OpenAI", ollama: "Ollama on this computer" })[N.ai.provider] + " with your question. Secrets that were recognised are replaced by [hidden]."; color: C.faint; font.pixelSize: 12 }
        Btn { anchors { right: parent.right; rightMargin: 10 } y: 8; text: "Close"; onClicked: { root.look = null; root.grab(); } }
        Scroll { anchors { fill: parent; margins: 18; topMargin: 64 } contentHeight: lt.height; Text { id: lt; width: parent.width - 10; text: root.look?.text ?? ""; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; color: C.dim; font { family: C.aether; pixelSize: 13 } } } }

    Item { id: foot; anchors.bottom: parent.bottom; width: parent.width; height: chips.height + box.height + 36
        Flow { id: chips; x: 20; y: 10; width: parent.width - 40; spacing: 6
            Repeater { model: root.kinds.map(k => k[0]).concat(N.attach.filter(a => !root.kinds.some(k => k[0] === a)))
                Rectangle { id: ch; required property string modelData; readonly property bool on: N.attach.includes(modelData); readonly property bool fit: root.fits === modelData && !on; width: cr.width + 20; height: 28; radius: 9; color: on ? C.ink_(0.2) : cm.containsMouse ? C.ink_(0.1) : C.ink_(0.045); border { width: 1; color: fit ? C.steel : "transparent" } Behavior on color { ColorAnimation { duration: C.quick } }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.flip(ch.modelData) }
                    Row { id: cr; x: 10; height: 28; spacing: 6; Icon { height: 28; size: 15; name: ch.on ? "check" : root.kinds.find(k => k[0] === ch.modelData)?.[2] ?? "attach_file"; color: ch.on ? C.ink : ch.fit ? C.steel : C.dim } T { height: 28; text: root.name(ch.modelData); font.pixelSize: 12; color: ch.on ? C.ink : ch.fit ? C.steel : C.dim }
                        Icon { visible: ch.on; height: 28; size: 16; name: "visibility"; color: C.dim; MouseArea { anchors { fill: parent; margins: -4 } cursorShape: Qt.PointingHandCursor; onClicked: N.ask("ai.look", { what: ch.modelData, text: N.draft }, r => root.look = r) } } } } } }
        Rectangle { id: box; x: 16; y: chips.height + 20; width: parent.width - 32; height: Math.min(150, Math.max(46, pen.contentHeight + 26)); radius: 9; color: C.ink_(0.075); border { width: 1; color: C.ink_(pen.activeFocus ? 0.24 : 0.08) }
            Flickable { id: pf; anchors { fill: parent; leftMargin: 15; rightMargin: 52; topMargin: 13; bottomMargin: 9 } clip: true; contentHeight: pen.contentHeight; boundsBehavior: Flickable.StopAtBounds
                TextEdit { id: pen; width: pf.width; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; color: C.ink; selectionColor: C.ink_(0.25); selectedTextColor: C.ink; selectByMouse: true; font { family: C.font; pixelSize: 14 } Keys.forwardTo: [N.hub]; text: N.draft; onTextChanged: if (N.draft !== text) N.draft = text
                    Connections { target: N; function onDraftChanged() { if (pen.text !== N.draft) { pen.text = N.draft; pen.cursorPosition = pen.length; } } }
                    onCursorRectangleChanged: { if (cursorRectangle.y < pf.contentY) pf.contentY = cursorRectangle.y; else if (cursorRectangle.y + cursorRectangle.height > pf.contentY + pf.height) pf.contentY = cursorRectangle.y + cursorRectangle.height - pf.height; }
                    T { visible: !pen.text; text: "Ask something"; color: C.faint; font.pixelSize: 14 } } }
            Rectangle { anchors { right: parent.right; bottom: parent.bottom; margins: 7 } width: 32; height: 32; radius: 7; readonly property bool can: N.writing || N.draft.trim() !== ""; color: can ? C.ink_(0.92) : C.ink_(0.1); Behavior on color { ColorAnimation { duration: C.quick } } Icon { anchors.centerIn: parent; name: N.writing ? "stop" : "arrow_upward"; size: 19; fill: 1; color: parent.can ? C.night : C.dim } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: N.writing ? N.stopAi() : N.send() } } }
        T { anchors { horizontalCenter: parent.horizontalCenter; bottom: box.top; bottomMargin: 46 } visible: N.note !== ""; text: N.note; color: N.noteBad ? C.hot : C.ink; padding: 9; leftPadding: 14; rightPadding: 14; Rectangle { z: -1; anchors.fill: parent; radius: 7; color: "#f61d2026"; border { width: 1; color: C.ink_(0.14) } } } }
}
