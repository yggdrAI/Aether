import QtQuick
import Quickshell.Widgets
import qs.components
// A cover. A new one fades in over the old one, once it is loaded.
ClippingRectangle {
    id: root
    property string source: ""
    property string sign: "music_note"
    property bool soft: true
    property bool crop: false
    radius: 8; color: O.ink_(0.055)
    property bool first: true
    property Image front: one
    onSourceChanged: { const back = front === one ? two : one; if (!source) { one.source = ""; two.source = ""; return; } if (first || !soft) { front.source = source; first = false; return; } back.source = source; if (back.status === Image.Ready) turn(back); }
    function turn(i: Image): void { if (i.source == Qt.resolvedUrl(source) && i !== front) front = i; }
    Icon { anchors.centerIn: parent; name: root.sign; size: Math.max(16, root.width * 0.3); color: O.ink_(0.2) }
    component Pic: Image { anchors.fill: parent; fillMode: root.crop ? Image.PreserveAspectCrop : Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(Math.ceil(root.width / 100) * 100, Math.ceil(root.width / 100) * 100); opacity: status === Image.Ready && root.front === this ? 1 : 0; scale: opacity === 1 || !root.soft ? 1 : 1.0 + 0.03 * (1 - opacity); onStatusChanged: if (status === Image.Ready) root.turn(this); Behavior on opacity { NumberAnimation { duration: root.soft ? 520 : 160; easing.type: Easing.InOutCubic } } }
    Pic { id: one } Pic { id: two }
}
