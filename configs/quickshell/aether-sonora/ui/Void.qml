import QtQuick
import qs.components
// Nothing here, and what to do about it
Column {
    id: root
    property string icon: "music_note"
    property string title: ""
    property string sub: ""
    default property alias extra: r.data
    spacing: 12; width: Math.min(440, parent.width - 40)
    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: root.icon; size: 40; color: O.faint }
    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.title; font { family: O.display; pixelSize: 22; weight: Font.DemiBold } wrapMode: Text.Wrap }
    T { visible: text; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.sub; color: O.dim; wrapMode: Text.Wrap; lineHeight: 1.25 }
    Row { id: r; anchors.horizontalCenter: parent.horizontalCenter; spacing: 10 }
}
