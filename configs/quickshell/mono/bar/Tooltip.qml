import QtQuick
import Quickshell
import qs.components

PopupWindow {
    id: root
    required property var bar
    readonly property bool mine: Tips.item?.QsWindow.window === bar
    readonly property bool want: Tips.shown && mine
    visible: want || body.opacity > 0.01
    color: "transparent"
    mask: Region {}
    implicitWidth: label.implicitWidth + 24
    implicitHeight: label.implicitHeight + 16 + 10
    anchor {
        window: root.bar
        adjustment: PopupAdjustment.SlideX
        edges: Edges.Bottom
        gravity: Edges.Bottom
        rect: {
            const i = Tips.item;
            if (!i || !root.mine) return Qt.rect(0, root.bar.height, 1, 1);
            const p = i.mapToItem(null, 0, 0);
            return Qt.rect(p.x, 0, i.width, root.bar.height);
        }
    }
    Glass {
        part: "popovers"
        spot: { const m = root.bar.margins, r = root.anchor.rect; return Qt.rect(m.left + r.x + r.width / 2 - root.width / 2, m.top + root.bar.height + 8, root.width, root.height - 10); }
        id: body
        y: root.want ? 8 : 3
        width: parent.width; height: parent.height - 10
        radius: 10; depth: 0
        opacity: root.want ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.ms(170) } }
        Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Label { id: label; anchors.centerIn: parent; text: Tips.text; font.pixelSize: 12; lineHeight: 1.25; elide: Text.ElideNone }
    }
}
