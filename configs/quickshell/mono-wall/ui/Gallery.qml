import QtQuick
import Quickshell
import qs.components
import qs.engine

// Thumbnail grid. Only the rows on screen exist, so large libraries stay light.
GridView {
    id: root
    property var paths: []
    property string empty: "No wallpapers here yet"
    property var chooser: null // set by the source picker: click picks instead of selecting
    readonly property int columns: Math.max(2, Math.floor(width / 215))
    readonly property var active: Object.values(Engine.showing).map(s => s.path)
    readonly property var used: new Set(Object.values(Config.c.assign).filter(s => s?.type === "wallpaper").map(s => s.id))
    cellWidth: Math.floor((width - 8) / columns); cellHeight: Math.round((cellWidth - 12) * 0.625) + 12
    clip: true; reuseItems: true; cacheBuffer: 300; boundsBehavior: Flickable.StopAtBounds
    model: ScriptModel { values: root.paths }
    keyNavigationEnabled: true; currentIndex: -1
    function pickAt(i: int): void { if (paths[i]) Nav.selected = paths[i]; }
    onCurrentIndexChanged: if (activeFocus && !chooser) pickAt(currentIndex)
    Keys.onReturnPressed: if (paths[currentIndex]) chooser ? chooser(paths[currentIndex]) : Nav.apply({ type: "wallpaper", id: paths[currentIndex] })
    delegate: Item {
        id: cell
        required property string modelData
        required property int index
        readonly property var item: Library.byPath[modelData] ?? null
        readonly property bool chosen: !root.chooser && Nav.selected === modelData
        readonly property bool liked: Config.c.favourites.includes(modelData)
        width: root.cellWidth; height: root.cellHeight
        Rectangle { anchors.fill: thumb; anchors.margins: -3; radius: 17; color: "transparent"; border { width: 2; color: cell.chosen || (root.activeFocus && cell.GridView.isCurrentItem) ? Theme.text : "transparent" } Behavior on border.color { ColorAnimation { duration: Theme.fast } } }
        Cover {
            id: thumb
            x: 4; y: 4; width: parent.width - 12; height: parent.height - 12; radius: 14
            item: cell.item; play: mouse.containsMouse
            scale: mouse.pressed ? 0.985 : 1
            Behavior on scale { NumberAnimation { duration: Theme.fast } }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 52; opacity: mouse.containsMouse || cell.chosen ? 1 : 0
                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.78) } }
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Label { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10; rightMargin: root.chooser ? 10 : 44 } text: cell.item?.name ?? "Missing file"; font.pixelSize: 12 }
            }
            Row {
                x: 8; y: 8; spacing: 5
                Tag { visible: root.active.includes(cell.modelData); icon: "radio_button_checked"; text: "Showing"; bright: true }
                Tag { visible: !root.active.includes(cell.modelData) && root.used.has(cell.modelData); icon: "check"; text: "In use" }
                Tag { visible: cell.item?.kind !== "image"; icon: cell.item?.kind === "video" ? "movie" : "animation"; text: "" }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: thumb; hoverEnabled: true
            onClicked: { root.forceActiveFocus(); root.currentIndex = cell.index; if (root.chooser) root.chooser(cell.modelData); else Nav.selected = cell.modelData; }
            onDoubleClicked: if (!root.chooser) Nav.apply({ type: "wallpaper", id: cell.modelData })
            Round { visible: !root.chooser && (mouse.containsMouse || cell.liked); anchors { right: parent.right; top: parent.top; margins: 8 } icon: "favorite"; on: cell.liked; onClicked: Engine.toggle("favourites", cell.modelData) }
            Round { visible: !root.chooser && mouse.containsMouse; anchors { right: parent.right; bottom: parent.bottom; margins: 8 } icon: "check"; on: true; onClicked: Nav.apply({ type: "wallpaper", id: cell.modelData }) }
        }
    }
    component Tag: Rectangle {
        property string icon
        property string text
        property bool bright: false
        height: 20; width: bits.implicitWidth + 12; radius: 10; color: bright ? Theme.text : Qt.rgba(0, 0, 0, 0.62)
        Row { id: bits; anchors.centerIn: parent; spacing: 3; Icon { name: icon; size: 12; height: 20; fill: 1; color: bright ? Theme.inverse : Theme.text } Label { visible: text !== ""; text: parent.parent.text; height: 20; font.pixelSize: 10; color: bright ? Theme.inverse : Theme.text } }
    }
    component Round: Rectangle {
        id: r
        property string icon
        property bool on: false
        signal clicked()
        width: 28; height: 28; radius: 14; color: rm.containsMouse ? "#ffffff" : Qt.rgba(0, 0, 0, 0.62)
        Icon { anchors.centerIn: parent; name: r.icon; size: 16; fill: r.on ? 1 : 0; color: rm.containsMouse ? "#0a0a0b" : "#ffffff" }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: r.clicked() }
    }
    Column {
        parent: root; anchors.centerIn: parent; spacing: 8; visible: !root.paths.length
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "wallpaper"; size: 34; color: Theme.textFaint }
        Label { text: root.empty; color: Theme.textFaint; horizontalAlignment: Text.AlignHCenter }
    }
    Rectangle { parent: root; anchors.right: parent.right; visible: root.contentHeight > root.height; width: 3; radius: 2; color: Theme.borderBright; y: root.visibleArea.yPosition * root.height; height: root.visibleArea.heightRatio * root.height }
}
