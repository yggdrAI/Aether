import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#0a0a0b"
    WlrLayershell.namespace: "aether-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    mask: Region {}
    property bool flip: false
    readonly property string source: "file://" + Settings.wallpaper
    onSourceChanged: { const next = flip ? a : b; next.source = source; }
    component Pic: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
        sourceSize: Qt.size(root.width * root.devicePixelRatio, 0)
        layer.enabled: Settings.greyscaleWallpaper
        layer.effect: MultiEffect { saturation: -1 }
        Behavior on opacity { NumberAnimation { duration: Theme.ms(700); easing.type: Easing.InOutCubic } }
    }
    // Crossfades between the two; the hidden one is unloaded to free memory
    Pic { id: a; source: root.source; opacity: root.flip ? 0 : 1; onStatusChanged: if (status === Image.Ready && root.flip && source == root.source) root.flip = false; onOpacityChanged: if (opacity === 0 && root.flip) source = "" }
    Pic { id: b; opacity: root.flip ? 1 : 0; onStatusChanged: if (status === Image.Ready && !root.flip && source == root.source) root.flip = true; onOpacityChanged: if (opacity === 0 && !root.flip) source = "" }
    Component.onCompleted: a.source = source
}
