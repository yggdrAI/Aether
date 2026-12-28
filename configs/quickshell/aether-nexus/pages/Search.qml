import QtQuick
import qs.components
import qs.core
import qs.ui

// Search field, categories, results, and the inspector beside them
Item {
    id: root
    readonly property int line: 42
    readonly property int best: 58
    readonly property int tile: N.items[0]?.kind === "emoji" ? 58 : 42
    readonly property int head: 36
    readonly property int top_: 122  // where results begin
    readonly property int foot: 46
    readonly property int side: width >= 900 ? 344 : width >= 740 ? 292 : 0 // no room: it comes only when asked for
    readonly property real cell: list.width / N.cols
    readonly property bool home: !N.q && N.cat === "all" && N.mode === "home"
    implicitHeight: N.tallScreen ? 740 : 652
    function grab(): void { field.forceActiveFocus(); }
    function atEnd(): bool { return field.cursorPosition === field.text.length; }
    function tall(r: var): int { return (r.head ? head : 0) + (r.tile ? tile : r.best ? best : line); }
    // The rest of the best match's name, to be taken over with the right arrow
    readonly property string rest: { const t = N.items[0]?.title ?? "", q = N.q; return q.length > 0 && !N.touched && !N.side && ["app", "folder", "file", "setting", "recent", "command", "workflow", "bookmark", "music"].includes(N.items[0]?.kind) && t.length > q.length && t.toLowerCase().startsWith(q.toLowerCase()) ? t.slice(q.length) : ""; }
    function complete(): bool { if (!rest) return false; N.q = N.q + rest; return true; }

    // ---- search
    Icon { id: glass; x: 26; height: 76; width: 26; size: 26; name: ({ shell: "terminal", command: "chevron_right", ai: "auto_awesome", files: "folder_open", emoji: "mood", answer: "folder_open" })[N.mode] ?? "search"; color: N.q ? C.ink : C.dim; Behavior on color { ColorAnimation { duration: C.calm } } onNameChanged: turn.restart(); Ease { id: turn; target: glass; property: "scale"; from: 0.8; to: 1 } }
    TextInput { id: field; x: 66; width: parent.width - 66 - 142; height: 76; verticalAlignment: TextInput.AlignVCenter; clip: true; color: C.ink; selectionColor: Qt.alpha(C.ice, 0.28); selectedTextColor: C.ink; selectByMouse: true; font { family: C.display; pixelSize: C.search; weight: Font.Normal; letterSpacing: -0.2 } Keys.forwardTo: [N.hub]
        text: N.q; onTextEdited: { N.q = text; pulse.restart(); }
        Connections { target: N; function onQChanged() { if (field.text !== N.q) { field.text = N.q; field.cursorPosition = N.q.length; } } }
        cursorDelegate: Rectangle { width: 2; radius: 1; color: C.ice; visible: field.activeFocus; SequentialAnimation on opacity { running: field.activeFocus && N.up; loops: Animation.Infinite; PauseAnimation { duration: 560 } NumberAnimation { to: 0; duration: 140 } PauseAnimation { duration: 340 } NumberAnimation { to: 1; duration: 140 } } }
        T { x: field.text ? 0 : 4; opacity: field.text ? 0 : 1; Behavior on opacity { Ease { duration: C.quick } } Behavior on x { Ease {} } height: parent.height; width: parent.width; text: N.on ? "Search or ask anything" : "The service is starting"; color: C.ink_(0.42); font: field.font }
        T { visible: root.rest !== "" && root.atEnd() && field.contentWidth + 60 < field.width; x: field.contentWidth + 1; width: Math.min(implicitWidth, field.width - x - 34); height: parent.height; text: root.rest; color: C.ink_(0.32); font: field.font
            Cap { x: parent.width + C.s2; anchors.verticalCenter: parent.verticalCenter; text: "→" } } }
    Row { anchors { right: parent.right; rightMargin: 18 } y: 22; spacing: 2
        Btn { flat: true; icon: "auto_awesome"; onClicked: N.goAi(N.q.replace(/^[?$>:]\s*/, ""), []) } Btn { flat: true; icon: "settings"; onClicked: N.goSettings("ai") } Btn { flat: true; icon: "power_settings_new"; onClicked: N.quiet_("set:Power menu") } }
    // Light under the field: it follows what you type, and runs along the line while something is still looking
    Item { x: 0; y: 76; width: parent.width; height: 1; clip: true
        Rectangle { anchors.fill: parent; color: C.line }
        Rectangle { id: beam; property real power: 0.55; width: 300; height: 1; x: 66 + Math.min(field.width, field.cursorRectangle.x) - 150; opacity: field.activeFocus ? power : 0; Behavior on x { Ease {} } Behavior on opacity { Ease {} } gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(C.ice, 0) } GradientStop { position: 0.5; color: C.ice } GradientStop { position: 1; color: Qt.alpha(C.ice, 0) } }
            Ease { id: pulse; target: beam; property: "power"; from: 1; to: 0.55; duration: Theme.ms(700) } }
        Rectangle { id: sweep; readonly property bool runs: N.busy && wait.ran; opacity: runs ? 1 : 0; Behavior on opacity { Ease {} } width: 240; height: 1; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(C.ice, 0) } GradientStop { position: 0.5; color: C.ice } GradientStop { position: 1; color: Qt.alpha(C.ice, 0) } } XAnimator on x { running: sweep.runs; from: -240; to: root.width; duration: 1100; loops: Animation.Infinite; easing.type: Easing.InOutSine } }
        Timer { id: wait; property bool ran: false; interval: 180; running: N.busy; onTriggered: ran = true } }
    Connections { target: N; function onBusyChanged() { if (!N.busy) wait.ran = false; } }

    // ---- categories
    Flickable { id: tabs; x: 16; y: 80; width: parent.width - 32; height: 40; contentWidth: tr.width; boundsBehavior: Flickable.StopAtBounds
        layer.enabled: contentWidth > width; layer.effect: Fade { side: 1; from: tabs.contentX > 1 ? 36 : 0; to: tabs.contentX < tabs.contentWidth - tabs.width - 1 ? 36 : 0 }
        Rectangle { id: lit; readonly property Item to: { rep.count; return rep.itemAt(N.cats.findIndex(c => c[0] === N.cat)); } x: (to?.x ?? 0) + 10; width: (to?.width ?? 20) - 20; y: 33; height: 2; radius: 1; color: C.ice; Behavior on x { Ease {} } Behavior on width { Ease {} } onToChanged: tabs.centre() }
        function centre(): void { const t = lit.to; if (t && width > 0) contentX = Math.max(0, Math.min(Math.max(0, tr.width - width), t.x + t.width / 2 - width / 2)); }
        onWidthChanged: centre()
        onContentWidthChanged: centre()
        Behavior on contentX { enabled: !tabs.moving; Ease {} }
        WheelHandler { onWheel: w => { const d = w.angleDelta.y || w.angleDelta.x; tabs.contentX = Math.max(0, Math.min(Math.max(0, tr.width - tabs.width), tabs.contentX - d)); } }
        Row { id: tr; Repeater { id: rep; model: N.cats; Item { required property var modelData; readonly property bool on: modelData[0] === N.cat; width: tt.implicitWidth + 20; height: 36; T { id: tt; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: C.body; color: parent.on ? C.ink : tm.containsMouse ? C.ink_(0.86) : C.faint; Behavior on color { ColorAnimation { duration: C.quick } } } MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { N.cat = modelData[0]; field.forceActiveFocus(); } } } } } }

    // ---- results
    ListView {
        id: list
        x: 12; y: root.top_; width: parent.width - 24 - (root.side ? root.side + 2 : 0); height: root.height - root.top_ - root.foot
        onWidthChanged: N.room = width
        opacity: !root.side && N.side ? 0.12 : 1; Behavior on opacity { Ease {} }
        layer.enabled: true; layer.effect: Fade { from: list.contentY - list.originY > 1 ? 26 : 0; to: list.contentY - list.originY < list.contentHeight - list.height - 1 ? 34 : 0 }
        header: Item { width: 1; height: 4 } footer: Item { width: 1; height: 10 } model: N.rows; currentIndex: N.row; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 500; reuseItems: false
        highlightMoveDuration: N.touched ? C.quick : 0; highlightMoveVelocity: -1; highlightResizeDuration: 0; preferredHighlightBegin: 26; preferredHighlightEnd: height - 34; highlightRangeMode: ListView.ApplyRange
        onModelChanged: if (!N.touched) positionViewAtBeginning()
        // A wheel moves in steps; a touchpad is smooth by itself
        WheelHandler { acceptedDevices: PointerDevice.Mouse; onWheel: w => { const lo = list.originY, hi = Math.max(lo, lo + list.contentHeight - list.height); roll.goal = Math.max(lo, Math.min(hi, (roll.running ? roll.goal : list.contentY) - w.angleDelta.y * 1.1)); roll.stop(); roll.from = list.contentY; roll.to = roll.goal; roll.start(); } }
        Ease { id: roll; property real goal: 0; target: list; property: "contentY"; duration: C.slow }
        // Another category comes from the side it lies on
        transform: Translate { id: slide }
        ParallelAnimation { id: enter; property int from: 1; Ease { target: slide; property: "x"; from: 22 * enter.from; to: 0; duration: C.slow } Ease { target: list.contentItem; property: "opacity"; from: 0; to: 1; duration: C.slow } }
        Connections { target: N; property int was: 0; function onCatChanged() { const i = N.cats.findIndex(c => c[0] === N.cat); enter.from = i < was ? -1 : 1; was = i; if (N.up) enter.restart(); } }
        highlight: Item { id: hl; width: list.width; readonly property var r: N.rows[N.row] ?? ({ from: 0, n: 1 })
            Glide { x: hl.r.tile ? (N.sel - hl.r.from) * root.cell : 0; width: hl.r.tile ? root.cell - (N.cols > 1 && root.tile < 50 ? 4 : 0) : parent.width; y: hl.r.head ? root.head : 0; height: hl.r.tile ? root.tile : hl.r.best ? root.best : root.line; visible: !!N.item?.id
                Behavior on x { enabled: N.touched; Ease {} } Behavior on width { enabled: N.touched; Ease {} } Behavior on height { enabled: N.touched; Ease {} } } }
        delegate: Item {
            id: e
            required property var modelData
            required property int index
            readonly property var it: N.items[modelData.from] ?? null
            width: list.width; height: root.tall(modelData)
            readonly property real come: Math.max(0, Math.min(1, N.wave * 1.9 - index * 0.07)) // one after the other when the window opens
            opacity: come; transform: Translate { y: (1 - e.come) * Theme.away("launcher", 12) }
            T { visible: !!e.modelData.head; x: C.s3; y: 11; height: 20; text: e.modelData.head; color: C.faint; font { pixelSize: C.small; weight: Font.Medium } }
            Loader { y: e.modelData.head ? root.head : 0; width: parent.width; height: parent.height - y; active: !!e.it; sourceComponent: e.modelData.tile ? tiles : single }
            Component { id: tiles; Row { Repeater { model: e.modelData.n; Tile { required property int index; width: root.cell; height: root.tile; at: e.modelData.from + index } } } }
            Component { id: single; Line { at: e.modelData.from; big: e.modelData.best } }
        }
    }
    Rectangle { visible: list.contentHeight > list.height + 1; x: list.x + list.width + 2; width: 3; radius: 2; color: C.ink; opacity: list.moving || roll.running ? 0.3 : 0; Behavior on opacity { Ease { duration: C.slow } } readonly property real way: list.height - 12; height: Math.max(30, way * list.height / Math.max(1, list.contentHeight)); y: list.y + 4 + Math.max(0, Math.min(1, (list.contentY - list.originY) / Math.max(1, list.contentHeight - list.height))) * (way - height) }

    MouseArea { x: 0; y: root.top_; width: parent.width - root.side; height: list.height; visible: N.side; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onPressed: N.side = false; onWheel: w => w.accepted = true }
    Stage { x: parent.width - width - 12; y: root.top_; width: (root.side || Math.min(344, parent.width)) - 12; height: root.height - root.top_ - root.foot; opacity: root.side || N.side ? 1 : 0; visible: opacity > 0; Behavior on opacity { Ease {} } }

    // ---- keys
    Item { anchors.bottom: parent.bottom; width: parent.width; height: root.foot
        T { x: 24; width: parent.width - hints.width - 60; height: parent.height; text: N.note; color: N.noteBad ? C.hot : C.ink; opacity: N.note ? 1 : 0; Behavior on opacity { Ease {} } }
        Row { x: 15; height: parent.height; opacity: root.home && !N.note && root.width >= 740 ? 1 : 0; visible: opacity > 0; Behavior on opacity { Ease {} } Repeater { model: [[">", "Commands"], ["$", "Shell"], ["?", "Assistant"], [":", "Emoji"]]; Item { id: chip; required property var modelData; anchors.verticalCenter: parent.verticalCenter; width: cr.width + 16; height: 27
            Rectangle { anchors.fill: parent; radius: 8; color: C.hover; opacity: cm.containsMouse ? 1 : 0; Behavior on opacity { Ease { duration: C.quick } } }
            Row { id: cr; anchors.centerIn: parent; spacing: 7; Cap { text: chip.modelData[0] } T { height: 19; text: chip.modelData[1]; color: cm.containsMouse ? C.ink : C.faint; font.pixelSize: C.small } }
            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { N.q = chip.modelData[0]; field.forceActiveFocus(); } } } } }
        Row { id: hints; anchors { right: parent.right; rightMargin: 15; verticalCenter: parent.verticalCenter } spacing: 2
            Hint { key: N.conf.keys?.next ?? ""; text: "Category"; visible: !N.note && !N.side; onUsed: N.turn(1) } Hint { key: N.conf.keys?.details ?? ""; text: N.side ? "Back" : "Actions"; visible: !!N.item?.id && N.item?.kind !== "emoji"; onUsed: N.details() } Hint { key: N.conf.keys?.run ?? ""; text: N.side ? (N.detail?.actions?.[N.act]?.label ?? "") : N.verb(N.item); visible: !!N.item?.id; onUsed: N.run(N.side ? N.detail?.actions?.[N.act]?.id ?? "" : "") } } }
}
