import QtQuick
import QtQuick.Dialogs
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var list: null
    function load(): void { Api.call("appimages", null, r => list = r); }
    function add(path: string): void { Api.act("appimage.register", { path }, () => { Nav.say("Added to the launcher"); load(); }); }
    Component.onCompleted: load()
    Connections { target: Api; function onChanged() { root.load(); } }
    Item { width: parent.width; height: 34; Note { width: parent.width - 260; text: "Programs in a single file. Adding one creates a launcher and an icon for it; the file stays where it is. It is never run just to read its details." } Row { anchors.right: parent.right; spacing: 6; Chip { implicitHeight: 34; icon: "refresh"; onClicked: root.load() } Chip { implicitHeight: 34; icon: "add"; text: "Add a file"; onClicked: pick.open() } } }
    Card {
        visible: (root.list?.length ?? 0) > 0; spacing: 2
        Repeater {
            model: root.list ?? []
            Row2 { id: l; required property var modelData; x: -8; width: parent.width + 16; height: 56; icon: Store.byId[modelData.id]?.icon ?? ""; symbol: "draft"; title: modelData.name; note: modelData.exists ? Store.home(modelData.path) : "The file is gone: " + Store.home(modelData.path); clickable: !!modelData.id; onClicked: Nav.open(modelData.id, "look")
                Label { height: 28; text: Api.size(l.modelData.size); color: Theme.textMuted; font.pixelSize: 11 } Chip { visible: !l.modelData.id; on: true; text: "Add"; onClicked: root.add(l.modelData.path) } Chip { visible: !!l.modelData.id && l.modelData.exists; icon: "play_arrow"; text: "Open"; onClicked: Store.launch(l.modelData.id) } Chip { icon: "folder_open"; onClicked: Store.openPath(l.modelData.folder) }
                Chip { visible: !!l.modelData.id; text: "Remove launcher"; onClicked: Api.act("appimage.unregister", { id: l.modelData.id }, () => { Nav.say("The launcher is gone, the file is still there"); root.load(); }) } Chip { visible: l.modelData.exists; danger: true; icon: "delete"; onClicked: Api.plan("appimage.remove", { path: l.modelData.path }) } }
        }
    }
    Empty { visible: root.list !== null && !root.list.length; anchors.horizontalCenter: parent.horizontalCenter; topPadding: 60; icon: "draft"; text: "No AppImages in Applications, Downloads or the other usual folders" }
    Card { Head { text: "Folders searched" } Repeater { model: Store.settings?.appimageDirs ?? []; Line { required property string modelData; title: modelData; Chip { icon: "close"; onClicked: { Store.set("appimageDirs", Store.settings.appimageDirs.filter(d => d !== modelData)); } } } } Field { width: 320; icon: "create_new_folder"; hint: "Add a folder, for example ~/Tools"; onDone: t => { if (/^[~\/]/.test(t.trim())) Store.set("appimageDirs", [...Store.settings.appimageDirs, t.trim()]); } } }
    FileDialog { id: pick; title: "Choose an AppImage"; nameFilters: ["AppImages (*.AppImage *.appimage)", "All files (*)"]; onAccepted: root.add(decodeURIComponent(selectedFile.toString().replace("file://", ""))) }
}
