import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services

// One notification: as a pop-up ("toast"), or in the notification centre, where it can be opened up,
// answered, or pushed away to the side.
Rectangle {
    id: root
    required property var entry
    property bool toast: false
    property bool grouped: false // its group already says which app it is
    property bool expanded: false
    property date now: new Date()
    readonly property bool hovered: hover.hovered
    readonly property bool canReply: entry?.live?.hasInlineReply ?? false
    readonly property var actions: (entry?.live?.actions ?? []).filter(a => a.identifier !== "default" && a.identifier !== "inline-reply" && a.text).slice(0, expanded || toast ? 6 : 3)
    property bool answering: false
    readonly property string age: {
        const t = entry?.time ?? now, s = Math.max(0, (now - t) / 1000);
        return s < 60 ? "now" : s < 3600 ? `${Math.floor(s / 60)} min` : Qt.formatDate(t, "yyyyMMdd") === Qt.formatDate(now, "yyyyMMdd") ? Qt.formatTime(t, "HH:mm") : Qt.formatDate(t, "d MMM") + ", " + Qt.formatTime(t, "HH:mm");
    }
    function answer(): void { if (toast) return Notifs.askReply(entry); answering = true; words.forceActiveFocus(); }
    function link(url: string): void { if (/^(https?|mailto):/i.test(url)) Panels.app(["xdg-open", url]); }
    implicitHeight: col.implicitHeight + 24
    clip: expanding.running
    Behavior on implicitHeight { enabled: !root.toast && Theme.motionOn; NumberAnimation { id: expanding; duration: Theme.normal; easing.type: Easing.OutCubic } }
    radius: Theme.radius + 2
    color: toast ? "transparent" : hovered ? Theme.surfaceHover : Theme.surface
    Glass { part: "toasts"; anchors.fill: parent; z: -1; visible: root.toast; radius: root.radius; depth: 0.4 }
    border { width: toast && !entry?.critical ? 0 : 1; color: entry?.critical ? Theme.red : Theme.border }
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    activeFocusOnTab: !toast
    Keys.onReturnPressed: Notifs.open(entry)
    Keys.onSpacePressed: expanded = !expanded
    Keys.onDeletePressed: Notifs.remove(entry)
    Keys.onPressed: e => { if (e.key === Qt.Key_R && canReply && !answering) { answer(); e.accepted = true; } }
    Ring { visible: root.activeFocus && !root.toast }
    Component.onCompleted: if (!toast && canReply && Notifs.replyTo === entry.key) { expanded = true; Qt.callLater(answer); }

    HoverHandler { id: hover }
    TapHandler { onTapped: Notifs.open(root.entry) }
    // Pushed to the right it goes away; let go earlier it springs back
    property real pull: 0
    transform: Translate { x: root.pull }
    opacity: 1 - Math.min(0.8, pull / 260)
    Behavior on pull { enabled: !drag.active; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    DragHandler {
        id: drag
        target: null; yAxis.enabled: false
        onActiveTranslationChanged: if (active) root.pull = Math.max(0, activeTranslation.x)
        onActiveChanged: if (!active) { if (root.pull > 110) { root.pull = 420; gone.start(); } else root.pull = 0; }
    }
    Timer { id: gone; interval: Theme.fast; onTriggered: Notifs.remove(root.entry) }

    ClippingRectangle {
        id: art
        visible: photo.status === Image.Ready || !root.grouped
        x: 12; y: 12; width: visible ? 36 : 0; height: 36; radius: 10; color: Theme.surface
        Image { id: photo; anchors.fill: parent; source: root.entry?.image ?? ""; visible: status === Image.Ready; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(72, 72); asynchronous: true }
    }
    AppIcon { anchors.centerIn: art; implicitSize: 24; icon: root.entry?.icon || "dialog-information"; lit: root.hovered; visible: !root.grouped && !photo.visible }
    Column {
        id: col
        x: art.visible ? 60 : 14; y: 12; width: parent.width - x - 12
        spacing: 3
        Item {
            width: parent.width; height: 14; visible: !root.grouped
            Label { text: root.entry?.app ?? ""; width: parent.width - 100; height: 14; color: Theme.textMuted; font.pixelSize: 11; textFormat: Text.PlainText }
            Label { anchors.right: parent.right; height: 14; text: root.age; color: Theme.textFaint; font.pixelSize: 11; visible: !root.hovered }
        }
        Item {
            width: parent.width; height: title.height; visible: title.text !== "" || root.grouped
            Rectangle { id: dot; visible: !root.toast && (root.entry?.unread ?? false); width: 7; height: 7; radius: 4; y: 5; color: root.entry?.critical ? Theme.red : Theme.accent }
            Label {
                id: title
                x: dot.visible ? 13 : 0; width: parent.width - x - (root.grouped ? 84 : 0); text: root.entry?.summary ?? ""
                font.weight: Font.DemiBold; textFormat: Text.PlainText; wrapMode: root.expanded ? Text.Wrap : Text.NoWrap; maximumLineCount: root.expanded ? 6 : 1
            }
            Label { visible: root.grouped && !root.hovered && !root.activeFocus; anchors.right: parent.right; height: 16; text: root.age; color: Theme.textFaint; font.pixelSize: 11 }
        }
        Label {
            id: message
            width: parent.width; text: root.entry?.body ?? ""; visible: text !== ""
            color: Theme.textMuted; font.pixelSize: 12; lineHeight: 1.2; linkColor: Theme.accent
            wrapMode: Text.Wrap; textFormat: Text.StyledText; maximumLineCount: root.expanded ? 60 : root.toast ? 3 : 2
            onLinkActivated: l => root.link(l)
        }
        Flow {
            width: parent.width; spacing: 6; topPadding: 6
            visible: !root.answering && (root.actions.length > 0 || root.canReply)
            PillButton { visible: root.canReply; text: "Reply"; onClicked: root.answer() }
            Repeater {
                model: root.actions
                PillButton { required property var modelData; text: modelData.text; width: Math.min(implicitWidth, col.width); onClicked: Notifs.invoke(root.entry, modelData) }
            }
        }
        Item {
            width: parent.width; height: 40; visible: root.answering
            Rectangle {
                y: 6; width: parent.width; height: 34; radius: 11; color: Theme.surface; border { width: 1; color: words.activeFocus ? Theme.accent : Theme.borderBright }
                Label { x: 12; height: 34; visible: !words.text; text: root.entry?.live?.inlineReplyPlaceholder || "Write a reply"; color: Theme.textFaint; font.pixelSize: 12 }
                TextInput {
                    id: words
                    anchors { fill: parent; leftMargin: 12; rightMargin: 40 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true; color: Theme.text; font { family: Theme.font; pixelSize: 12 }
                    selectByMouse: true; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
                    Keys.onReturnPressed: Notifs.reply(root.entry, words.text) // taken here, or the card would open the app as well
                    Keys.onEnterPressed: Notifs.reply(root.entry, words.text)
                    Keys.onEscapePressed: { root.answering = false; root.forceActiveFocus(); }
                }
                BarButton { anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter } enabled: words.text.trim() !== ""; opacity: enabled ? 1 : 0.4; onClicked: Notifs.reply(root.entry, words.text); Icon { name: "send"; size: 16; fill: 1; height: 28; color: Theme.accent } }
            }
        }
    }
    Row {
        anchors { right: parent.right; top: parent.top; margins: 5 }
        opacity: root.hovered || root.activeFocus ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        BarButton { visible: !root.toast && (root.expanded || message.truncated || title.truncated || (root.entry?.live?.actions.length ?? 0) > 4); onClicked: root.expanded = !root.expanded; Icon { name: "expand_more"; size: 17; height: 28; rotation: root.expanded ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.normal } } } }
        BarButton { onClicked: Notifs.remove(root.entry); Icon { name: "close"; size: 15; height: 28 } }
    }
}
