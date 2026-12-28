import QtQuick
// The title of a page, with what belongs to it on the right
Item { id: root; property string title: ""; property string sub: ""; default property alias content: r.data; width: parent?.width ?? 0; height: 58
    Column { y: 8; T { text: root.title; font { family: O.display; pixelSize: 23; weight: Font.DemiBold } } M { visible: !!root.sub; text: root.sub; font.pixelSize: 12; color: O.faint } }
    Row { id: r; anchors.right: parent.right; y: 12; spacing: 8 } }
