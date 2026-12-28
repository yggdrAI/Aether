import QtQuick
// A quiet surface with a title
Rectangle {
    id: root
    property string title: ""
    property string aside: ""
    property int pad: 18
    default property alias content: inner.data
    readonly property real headroom: title ? 48 : pad
    implicitHeight: inner.childrenRect.height + headroom + pad; radius: 18; color: O.ink_(0.035); border { width: 1; color: O.ink_(0.055) }
    T { visible: !!root.title; x: root.pad; y: 14; height: 20; text: root.title; font.weight: Font.DemiBold }
    M { anchors { right: parent.right; rightMargin: root.pad } y: 14; height: 20; text: root.aside; color: O.faint }
    Item { id: inner; x: root.pad; y: root.headroom; width: root.width - 2 * root.pad; height: childrenRect.height }
}
