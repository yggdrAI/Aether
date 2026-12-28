import QtQuick
import QtQuick.Dialogs
import Quickshell
import qs.components
import qs.core

// Choose an icon from a theme or a file, look at it, then use it
Sheet {
    id: root
    property var target: null
    property var themes: []
    property string theme: "hicolor"
    property var found: []
    property string chosen: ""
    open: Nav.iconFor !== null; wide: 860; high: 700
    onDismissed: Nav.iconFor = null
    onOpenChanged: if (open) { target = Nav.iconFor; chosen = ""; if (!themes.length) Api.call("icons.themes", null, r => { themes = r.filter(t => !["default", "Bibata-Modern-Ice"].includes(t.id)); }); find.input.text = ""; look(); find.input.forceActiveFocus(); }
    function look(): void { Api.call("icons.browse", { theme, q: find.current }, r => found = r); }
    function use(): void { const done = () => { Nav.iconFor = null; Nav.say("Icon changed"); }; if (target.pick) { target.pick(chosen); Nav.iconFor = null; } else if (target.dock) Api.act("dock.edit", { op: "item", id: target.id, set: { icon: chosen } }, done); else Api.act("icon.set", { id: target.id, icon: chosen }, done); }
    Timer { id: typing; interval: 140; onTriggered: root.look() }
    Label { height: 28; width: parent.width - 60; text: "Icon for " + (root.target?.name ?? ""); font { family: "Inter Display"; pixelSize: 19; weight: Font.DemiBold } }
    Chip { anchors.right: parent.right; icon: "close"; onClicked: root.dismissed() }
    Flow { id: bar; y: 40; width: parent.width; spacing: 6; Field { id: find; width: 200; height: 28; icon: "search"; hint: "Search icons"; input.onTextChanged: typing.restart() } Repeater { model: root.themes; Chip { required property var modelData; text: modelData.name; on: root.theme === modelData.id; onClicked: { root.theme = modelData.id; root.look(); } } } Chip { icon: "folder_open"; text: "From a file"; onClicked: file.open() } }
    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 12; bottom: foot.top; bottomMargin: 12 } clip: true; boundsBehavior: Flickable.StopAtBounds; cellWidth: Math.floor((width - 8) / 9); cellHeight: 84
        model: ScriptModel { values: root.open ? root.found : []; objectProp: "path" }
        delegate: Rectangle { id: c; required property var modelData; width: grid.cellWidth - 4; height: 80; radius: 12; color: root.chosen === modelData.path ? Theme.surfaceActive : t.containsMouse ? Theme.surfaceHover : "transparent"; border { width: root.chosen === modelData.path ? 1 : 0; color: Theme.accent }
            Image { anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 42; height: 42; sourceSize: Qt.size(64, 64); asynchronous: true; fillMode: Image.PreserveAspectFit; source: "file://" + c.modelData.path } Label { x: 4; y: 56; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: c.modelData.name; font.pixelSize: 10; color: Theme.textFaint }
            MouseArea { id: t; anchors.fill: parent; hoverEnabled: true; onClicked: root.chosen = c.modelData.path; onDoubleClicked: { root.chosen = c.modelData.path; root.use(); } } }
    }
    Scroll { view: grid }
    Item { id: foot; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 72
        Row { spacing: 16; visible: root.chosen !== ""; Repeater { model: [64, 44, 28, 18]; Image { required property int modelData; anchors.verticalCenter: parent.verticalCenter; width: modelData; height: modelData; sourceSize: Qt.size(128, 128); smooth: true; mipmap: true; fillMode: Image.PreserveAspectFit; source: root.chosen ? "file://" + root.chosen : "" } } }
        Note { anchors.verticalCenter: parent.verticalCenter; visible: !root.chosen; width: 420; text: "SVG, PNG, WebP or ICO. The app's own files are never changed."; color: Theme.textFaint }
        Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8; Chip { implicitHeight: 34; visible: !root.target?.pick; text: "Original"; onClicked: { root.chosen = ""; root.use(); } } Chip { implicitHeight: 34; on: true; enabled: root.chosen !== ""; text: "Use this icon"; onClicked: root.use() } } }
    FileDialog { id: file; title: "Choose an icon"; nameFilters: ["Icons (*.svg *.png *.webp *.ico *.ICO)"]; onAccepted: { const p = decodeURIComponent(selectedFile.toString().replace("file://", "")); if (/\.ico$/i.test(p)) Api.act("icons.take", { path: p }, r => root.chosen = r); else root.chosen = p; } } // an ICO holds several sizes: the backend picks the largest
}
