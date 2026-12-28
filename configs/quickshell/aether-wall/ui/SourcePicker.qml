import QtQuick
import qs.components
import qs.engine

// Asks for a wallpaper, collection, slideshow or schedule
Rectangle {
    id: root
    readonly property bool open: Nav.asking !== null
    property string tab: "wallpaper"
    property string search: ""
    readonly property var tabs: [["wallpaper", "Wallpapers"], ["collection", "Collections"], ["slideshow", "Slideshows"], ...(Nav.asking?.schedules ? [["schedule", "Schedules"]] : [])]
    function choose(src: var): void { const a = Nav.asking; Nav.asking = null; a.done(src); }
    color: Qt.rgba(0, 0, 0, 0.55); radius: 14; opacity: open ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    onOpenChanged: if (open) { tab = "wallpaper"; search = ""; forceActiveFocus(); }
    Keys.onEscapePressed: Nav.asking = null
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: Nav.asking = null; onWheel: {} }
    Rectangle {
        anchors.centerIn: parent; width: Math.min(parent.width - 80, 860); height: parent.height - 90; radius: 20; color: Qt.alpha(Theme.glass, 0.97); border { width: 1; color: Theme.borderBright }
        scale: root.open ? 1 : 0.97; Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }
        Choice { x: 18; y: 18; options: root.tabs; value: root.tab; onPicked: v => root.tab = v }
        Field { anchors { right: parent.right; rightMargin: 56 } y: 16; width: 180; icon: "search"; hint: "Search"; visible: root.tab === "wallpaper"; input.onTextChanged: root.search = current }
        Chip { anchors { right: parent.right; rightMargin: 18 } y: 18; icon: "close"; onClicked: Nav.asking = null }
        Loader {
            anchors { fill: parent; margins: 18; topMargin: 60 } active: root.open
            sourceComponent: root.tab === "wallpaper" ? walls : others
        }
        Component { id: walls; Gallery { chooser: p => root.choose({ type: "wallpaper", id: p }); paths: { const q = root.search.toLowerCase(); return Library.items.filter(i => !q || `${i.name} ${i.category}`.toLowerCase().includes(q)).map(i => i.path); } } }
        Component {
            id: others
            Page {
                Label { visible: !Config.c[root.tab + "s"].length; width: parent.width; height: 160; horizontalAlignment: Text.AlignHCenter; text: `No ${root.tab}s yet`; color: Theme.textFaint }
                Repeater {
                    model: Config.c[root.tab + "s"]
                    Rectangle {
                        id: row
                        required property var modelData
                        width: parent.width; height: 66; radius: 14; color: m.containsMouse ? Theme.surfaceHover : Theme.surface
                        Cover { x: 6; y: 6; width: 90; height: 54; radius: 9; item: Engine.cover({ type: root.tab, id: row.modelData.id }) }
                        Label { x: 110; height: parent.height; text: row.modelData.name }
                        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.choose({ type: root.tab, id: row.modelData.id }) }
                    }
                }
            }
        }
    }
}
