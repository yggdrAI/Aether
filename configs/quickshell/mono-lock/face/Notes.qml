import QtQuick
import Quickshell.Widgets
import qs.components

// Notifications. What may be read here was decided by the shell before it wrote them down.
Column {
    id: root
    required property var face
    property color ink
    readonly property string show: Look.c.notes.show
    readonly property var list: show === "off" || show === "count" ? [] : (Look.notes.list ?? []).slice(0, 3)
    readonly property int count: show === "off" ? 0 : Look.notes.count ?? 0
    readonly property int rest: count - list.reduce((n, e) => n + (e.n ?? 1), 0)
    spacing: 8
    Repeater {
        model: root.list
        Frost {
            id: card
            required property var modelData
            face: root.face; radius: 18
            width: 340; height: body.visible ? 62 : 44
            IconImage { id: pic; x: 12; anchors.verticalCenter: parent.verticalCenter; implicitSize: 22; source: card.modelData.icon; visible: card.modelData.icon !== "" }
            Icon { x: 13; height: parent.height; visible: !pic.visible; name: "notifications"; size: 20; fill: 1; color: root.ink }
            Label { x: 46; y: body.visible ? 11 : 0; height: body.visible ? 18 : parent.height; width: parent.width - 60; text: card.modelData.title || card.modelData.app; textFormat: Text.PlainText; color: root.ink; font { pixelSize: 13; weight: Font.DemiBold } }
            Label { id: body; visible: text !== ""; x: 46; y: 31; width: parent.width - 60; text: card.modelData.text ?? ""; textFormat: Text.PlainText; maximumLineCount: 1; color: root.ink; opacity: 0.78; font.pixelSize: 12 }
        }
    }
    Label { width: 340; visible: root.rest > 0; horizontalAlignment: Text.AlignHCenter; color: root.ink; opacity: 0.85; font.pixelSize: 12; text: root.list.length ? `${root.rest} more` : `${root.count} notification${root.count === 1 ? "" : "s"}` }
}
