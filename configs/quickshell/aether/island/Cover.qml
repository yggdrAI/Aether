import QtQuick
import Quickshell.Widgets
import qs.components
import qs.services

// Album artwork, or the app's icon until there is some. With "badge" the app also sits on the corner of the artwork.
Item {
    id: root
    property bool badge: false
    readonly property var app: Media.app(Island.player)
    readonly property bool art: pic.status === Image.Ready
    ClippingRectangle {
        anchors.fill: parent; color: Tint.w(0.09); radius: width * 0.24
        AppIcon { visible: root.app.icon !== "" && !root.art; anchors.centerIn: parent; implicitSize: Math.round(root.width * 0.56); icon: root.app.icon }
        Glyph { visible: root.app.icon === "" && !root.art; anchors.centerIn: parent; size: root.width * 0.5; name: "music"; color: Tint.w(0.6) }
        Image { id: pic; anchors.fill: parent; source: Island.player?.trackArtUrl ?? ""; sourceSize: Qt.size(200, 200); fillMode: Image.PreserveAspectCrop; asynchronous: true; retainWhileLoading: true; mipmap: true }
    }
    Rectangle {
        visible: root.badge && root.art && root.app.icon !== ""
        anchors { right: parent.right; bottom: parent.bottom; margins: -4 } width: Math.round(12 + root.width * 0.11); height: width; radius: width / 2; color: Qt.alpha(Tint.body, 1)
        AppIcon { anchors { fill: parent; margins: 2 } icon: root.app.icon }
    }
}
