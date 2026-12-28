import QtQuick
import qs.core
// The small picture of a aether-capture. Made the first time it is seen, not before.
Item {
    id: root
    property var of: ({})
    property bool fit: false
    property string made: ""
    readonly property string src: made || of.thumb || ""
    onOfChanged: { made = ""; ask(); }
    Component.onCompleted: ask()
    function ask(): void { if (of.id && !of.thumb && !of.gone && of.kind !== "audio") { const id = of.id; S.ask({ do: "thumb", id }, d => { if (d && root && root.of.id === id) root.made = d; }); } }
    Image { id: im; anchors.fill: parent; source: O.url(root.src); asynchronous: true; cache: true; fillMode: root.fit ? Image.PreserveAspectFit : Image.PreserveAspectCrop; verticalAlignment: root.fit ? Image.AlignVCenter : Image.AlignTop; opacity: status === Image.Ready ? 1 : 0; visible: !root.of.private || root.fit; Behavior on opacity { NumberAnimation { duration: O.ms(180) } } }
    L { visible: !im.visible || im.status !== Image.Ready; anchors.centerIn: parent; name: root.of.gone ? "triangle-alert" : root.of.private ? "eye-off" : root.of.kind === "audio" ? "music" : root.of.kind === "record" ? "video" : "image"; size: 24; color: O.faint }
}
