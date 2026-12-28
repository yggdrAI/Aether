import QtQuick
import Quickshell.Widgets
import qs.components
import qs.engine

// Rounded thumbnail of a library entry. Live wallpapers draw themselves.
ClippingRectangle {
    id: root
    property var item: null
    property bool play: false
    radius: 12; color: Theme.surface
    contentUnderBorder: true
    Image {
        anchors.fill: parent; visible: root.item?.kind !== "shader"
        source: Library.url(root.item?.thumb ?? ""); asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
        sourceSize.width: Math.min(640, Math.ceil(root.width * 1.25))
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    }
    Loader {
        anchors.fill: parent; active: root.item?.kind === "shader"
        sourceComponent: ShaderEffect {
            property real time: 20
            property vector2d res: Qt.vector2d(width, height)
            fragmentShader: Library.url(root.item?.qsb ?? ""); blending: false
            NumberAnimation on time { running: root.play; from: 20; to: 620; duration: 600000 }
        }
    }
    Icon { anchors.centerIn: parent; visible: !root.item; name: "wallpaper"; size: 22; color: Theme.textFaint }
}
