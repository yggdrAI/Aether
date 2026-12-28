import QtQuick
import Quickshell
import qs.components
import qs.core
// The small player. Drag its corner to any size: a slim strip, or a cover with everything on it.
Item {
    id: root
    property bool clear: S.conf.miniClear ?? false
    signal expand()
    signal shut()
    signal grab()
    readonly property bool tall: height > 190
    readonly property bool hot: hv.hovered
    HoverHandler { id: hv }
    DragHandler { target: null; onActiveChanged: if (active) root.grab() } // move it by any empty place
    Ground { anchors.fill: parent; visible: !root.clear; dense: 0.9 }
    // Rows shared by both shapes; on a clear ground the letters carry a shadow of their own
    component W: T { style: root.clear ? Text.Raised : Text.Normal; styleColor: "#c0000000" }
    component Keys_: Row { spacing: 2; G { anchors.verticalCenter: parent.verticalCenter; icon: "skip_previous"; size: 21; onClicked: S.ctl("previous") } G { icon: S.playing ? "pause" : "play_arrow"; size: 22; solid: true; onClicked: S.ctl("toggle") } G { anchors.verticalCenter: parent.verticalCenter; icon: "skip_next"; size: 21; onClicked: S.ctl("next") } }
    component Way: Bar { value: S.len ? S.pos / S.len : 0; enabled: S.canSeek; onSettled: v => S.ctl("seek", v * S.len) }
    Row { z: 5; anchors { right: parent.right; top: parent.top; margins: 4 } opacity: root.hot ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
        G { icon: "keep"; size: 13; on: S.conf.miniTop ?? false; fill: on; onClicked: S.set("miniTop", !S.conf.miniTop) } G { icon: "opacity"; size: 13; on: root.clear; onClicked: S.set("miniClear", !root.clear) } G { icon: "open_in_full"; size: 13; onClicked: root.expand() } G { icon: "close"; size: 13; onClicked: root.shut() } }
    W { visible: !S.track; anchors.centerIn: parent; text: "Nothing playing"; color: O.dim }
    Item { visible: !!S.track && !root.tall; anchors { fill: parent; margins: 12 }
        Art { id: a; height: parent.height; width: height; radius: S.spot ? 4 : 10; source: S.url(S.cover); MouseArea { anchors.fill: parent; onClicked: root.expand() } }
        Column { x: a.width + 14; width: parent.width - x - ks.width - 14; y: Math.max(0, (parent.height - 24 - height) / 2); spacing: 1; W { width: parent.width; text: S.track?.title ?? ""; font { pixelSize: 14; weight: Font.DemiBold } } W { width: parent.width; text: S.track?.artist ?? ""; color: O.dim; font.pixelSize: 12 } }
        Keys_ { id: ks; anchors.right: parent.right; y: Math.max(root.hot ? 14 : 0, (parent.height - 24 - height) / 2); Behavior on y { NumberAnimation { duration: Theme.ms(140) } } }
        Way { x: a.width + 14; anchors.bottom: parent.bottom; anchors.bottomMargin: -6; width: parent.width - x } }
    Item { visible: !!S.track && root.tall; anchors { fill: parent; margins: 14 }
        Art { id: ta; anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: Math.min(parent.width, parent.height - 142); height: width; radius: S.spot ? 8 : 14; source: S.url(S.cover); MouseArea { anchors.fill: parent; onClicked: root.expand() } }
        Column { anchors { bottom: parent.bottom } width: parent.width; spacing: 4; W { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: S.track?.title ?? ""; font { pixelSize: 16; weight: Font.DemiBold } } W { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: S.track?.artist ?? ""; color: O.dim } Way { width: parent.width } Keys_ { anchors.horizontalCenter: parent.horizontalCenter } } }
}
