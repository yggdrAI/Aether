import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.components
import qs.services

Overlay {
    id: root
    name: "wallpaper"
    property var files: []
    function choose(i: int): void { if (files[i]) { Settings.wallpaper = files[i]; Settings.save(); } }
    onOpenChanged: if (open) { finder.running = true; strip.forceActiveFocus(); }
    Process {
        id: finder
        command: ["sh", "-c", "find -L \"$HOME/Pictures/Wallpapers\" \"$HOME/Pictures\" /usr/share/wallpapers /usr/share/noctalia/assets/noctalia-wallpaper.png -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null | grep -vE 'splash' | awk '!s[$0]++'"]
        stdout: StdioCollector { onStreamFinished: { root.files = text.trim().split("\n").filter(f => f); strip.currentIndex = Math.max(0, root.files.indexOf(Settings.wallpaper)); } }
    }
    anchors { left: true; right: true; bottom: true }
    implicitHeight: 250
    Rectangle {
        x: 8; width: parent.width - 16; height: 226; y: 16 + root.away * 60; opacity: root.progress
        radius: 26; color: Theme.glass
        border { width: 1; color: Theme.border }
        Label { x: 22; y: 12; height: 28; text: "Wallpaper"; font { pixelSize: 14; weight: Font.DemiBold } }
        PillButton { anchors { right: parent.right; rightMargin: 16 } y: 12; text: Settings.greyscaleWallpaper ? "Greyscale on" : "Greyscale off"; onClicked: { Settings.greyscaleWallpaper = !Settings.greyscaleWallpaper; Settings.save(); } }
        ListView {
            id: strip
            x: 16; y: 52; width: parent.width - 32; height: 158
            orientation: ListView.Horizontal; spacing: 10; clip: true
            highlightMoveDuration: Theme.slow; preferredHighlightBegin: width / 2 - 130; preferredHighlightEnd: width / 2 + 130; highlightRangeMode: ListView.ApplyRange
            model: root.open ? root.files : []
            Keys.onLeftPressed: decrementCurrentIndex()
            Keys.onRightPressed: incrementCurrentIndex()
            Keys.onReturnPressed: root.choose(currentIndex)
            Keys.onEscapePressed: Ui.close()
            delegate: ClippingRectangle {
                id: thumb
                required property string modelData
                required property int index
                readonly property bool chosen: Settings.wallpaper === modelData
                width: 260; height: 154; radius: 16; color: Theme.surface
                border { width: chosen ? 2 : 1; color: chosen ? Theme.accent : ListView.isCurrentItem ? Theme.textMuted : Theme.border }
                contentInsideBorder: false
                Image { anchors.fill: parent; source: "file://" + thumb.modelData; sourceSize: Qt.size(260, 0); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } } }
                MouseArea { anchors.fill: parent; onClicked: { strip.currentIndex = thumb.index; root.choose(thumb.index); } }
            }
        }
    }
}
