import QtQuick
import qs.components
import qs.core
// A slab of dark glass: light from above, no outline to speak of
Item {
    id: root
    property string title: ""
    property string icon: ""
    property string code: ""
    property string aside: ""
    property color asideColor: O.faint
    property bool alarm: false
    property bool lit: false
    property bool bare: false      // no slab, only the text on the window
    property var legend: []
    property int pad: 20
    default property alias content: inner.data
    readonly property real headroom: title ? 50 : pad
    property bool link: false
    signal opened()
    implicitHeight: inner.childrenRect.height + headroom + pad
    Rectangle {
        visible: !root.bare; anchors.fill: parent; radius: 20
        gradient: Gradient { GradientStop { position: 0; color: O.ink_(tap.containsMouse ? 0.085 : 0.056) } GradientStop { position: 0.55; color: O.ink_(tap.containsMouse ? 0.045 : 0.028) } GradientStop { position: 1; color: O.ink_(0.018) } }
        border { width: root.alarm ? 1 : 0; color: Qt.alpha(O.hot, 0.55) }
    }
    Rectangle { visible: !root.bare; x: 24; width: parent.width - 48; height: 1; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: O.ink_(root.lit ? 0.3 : 0.17) } GradientStop { position: 1; color: "transparent" } } }
    MouseArea { id: tap; anchors.fill: parent; enabled: root.link; hoverEnabled: root.link; cursorShape: root.link ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: root.opened() }
    T { id: ti; visible: !!root.title; x: root.pad; y: 15; height: 20; width: Math.min(implicitWidth, root.width - 60); text: root.title; color: O.ink_(0.82); font.weight: Font.DemiBold }
    T { anchors { right: parent.right; rightMargin: root.pad } y: 15; height: 20; width: Math.max(0, Math.min(implicitWidth, root.width - ti.width - 60)); text: root.aside; color: root.asideColor; font.pixelSize: 12 }
    Legend { visible: root.legend.length > 0; anchors { right: parent.right; rightMargin: root.pad } y: 18; lines: root.legend }
    Item { id: inner; x: root.pad; y: root.headroom; width: root.width - 2 * root.pad; height: root.height - root.headroom - root.pad }
}
