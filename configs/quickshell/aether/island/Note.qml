import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services

// A notification. Opened: all of it, with the app's own buttons.
Item {
    id: root
    property var d: null
    property bool shown: true
    property bool large: false
    readonly property var e: d?.note ?? null
    readonly property string body: (e?.body ?? "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").trim()
    readonly property bool hush: !large && Island.secret(e) // opened by hand it says everything
    readonly property string line_: hush ? "Hidden  ·  click to read" : body.replace(/\s+/g, " ")
    readonly property var acts: (e?.live?.actions ?? []).filter(a => a.identifier !== "default" && a.text)
    readonly property string icon: { const i = (e?.icon ?? "").replace("file://", ""); return i.startsWith("/") || i && Quickshell.iconPath(i, true) ? i : ""; }
    readonly property real side: large ? 40 : 32
    implicitWidth: large ? 380 : Math.round(Math.min(360, Math.max(220, 54 + Math.max(head.implicitWidth + app.implicitWidth + 12, line.implicitWidth) + 20)))
    implicitHeight: large ? Math.round(Math.max(66, 38 + text.height + 8) + 48) : 50
    Item {
        id: pic
        x: root.large ? 18 : 10; y: root.large ? 18 : 9; width: root.side; height: root.side
        ClippingRectangle { visible: (root.e?.image ?? "") !== "" && !root.hush; anchors.fill: parent; radius: width * 0.26; color: "transparent"; Image { anchors.fill: parent; source: root.e?.image ?? ""; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop; asynchronous: true } }
        AppIcon { visible: (!root.e?.image || root.hush) && root.icon !== ""; anchors.fill: parent; icon: root.icon }
        Glyph { visible: (!root.e?.image || root.hush) && !root.icon; anchors.centerIn: parent; size: 18; name: "bell" }
    }
    // small
    Words { id: head; visible: !root.large; x: 54; y: root.line_ ? 8 : 0; height: root.line_ ? 17 : 50; width: root.width - 54 - 20 - app.width - 8; text: (root.hush ? root.e?.app : root.e?.summary) ?? "" }
    Words { id: app; visible: !root.large; anchors { right: parent.right; rightMargin: 18 } y: head.y; height: head.height; width: Math.min(implicitWidth, 110); text: Island.more ? "+" + Island.more : root.hush ? "" : root.e?.app ?? ""; color: Tint.w(0.45); font { pixelSize: 11; weight: Font.Medium } }
    Words { id: line; visible: !root.large && root.line_ !== ""; x: 54; y: 25; width: root.width - 54 - 18; text: root.line_; color: Tint.w(0.65); font { pixelSize: 12; weight: Font.Medium } }
    Rectangle { visible: root.e?.critical ?? false; width: 5; height: 5; radius: 3; color: Tint.red; x: pic.x - 1; y: pic.y - 1 }
    // large
    Words { visible: root.large; x: 72; y: 17; width: root.width - 92; text: (root.e?.app ?? "") + "  ·  " + Qt.formatTime(root.e?.time ?? new Date(), "HH:mm"); color: Tint.w(0.45); font { pixelSize: 11; weight: Font.Medium } }
    Column {
        id: text
        visible: root.large; x: 72; y: 33; width: root.width - 92; spacing: 3
        Words { width: parent.width; text: root.e?.summary ?? ""; font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Words { visible: root.body !== ""; width: parent.width; text: root.body; color: Tint.w(0.68); font { pixelSize: 12; weight: Font.Medium } wrapMode: Text.Wrap; maximumLineCount: 5; lineHeight: 1.12 }
    }
    Row {
        visible: root.large; anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 14 } spacing: 8
        Word { visible: root.e?.live?.hasInlineReply ?? false; strong: true; text: "Reply"; onClicked: { const e = root.e; Island.close(); Notifs.askReply(e); } }
        Word { visible: !(root.e?.live?.hasInlineReply ?? false) && ((root.e?.desktop ?? "") !== "" || (root.e?.live?.actions ?? []).some(a => a.identifier === "default")); strong: true; text: "Open"; onClicked: { const e = root.e; Island.openedNote = null; Island.opened = ""; Notifs.open(e); } }
        Repeater { model: root.large ? root.acts.slice(0, 2) : []; Word { required property var modelData; implicitWidth: Math.min(104, Math.max(60, modelData.text.length * 7 + 28)); text: modelData.text; onClicked: { const e = root.e; Island.openedNote = null; Island.opened = ""; Notifs.invoke(e, modelData); Notifs.hideToast(e); } } }
        Word { text: "Dismiss"; onClicked: { const e = root.e; Island.openedNote = null; Island.opened = ""; Notifs.remove(e); } }
    }
}
