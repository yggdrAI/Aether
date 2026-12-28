import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    readonly property var u: Store.updates
    property var pick: []       // chosen Flatpak and AUR updates
    property var log: null
    property var news: []
    Component.onCompleted: { if (!u.time) Store.check(); Api.call("updates.news", null, r => news = r); }
    Item {
        width: parent.width; height: 34
        Label { height: 34; color: Theme.textMuted; text: Store.checking ? "Checking the servers…" : root.u.time ? "Checked " + Api.when(root.u.time).toLowerCase() : "Not checked yet" }
        Row { anchors.right: parent.right; spacing: 6; Chip { implicitHeight: 34; icon: "refresh"; text: "Check now"; enabled: !Store.checking; onClicked: Store.check() } Chip { implicitHeight: 34; on: true; visible: root.u.repo.length > 0; icon: "deployed_code_update"; text: "Update the system"; onClicked: Api.plan("plan.upgrade") } }
    }
    Card { visible: !!root.u.restart; Row { spacing: 12; Icon { name: "restart_alt"; size: 22 } Note { width: root.width - 90; text: "Restart to finish. " + root.u.restart; color: Theme.text } } }
    Empty { visible: !Store.updateCount; anchors.horizontalCenter: parent.horizontalCenter; topPadding: 60; busy: Store.checking; icon: Store.checking ? "progress_activity" : "check_circle"; text: Store.checking ? "Checking the servers" : "Everything is up to date" }
    component Item_: Row2 {
        id: it
        required property var modelData
        property bool selectable: false
        property string kind
        x: -8; width: parent.width + 16; title: modelData.title || modelData.name; note: modelData.security ? `${modelData.security.severity} security fix: ${modelData.security.kind}, ${modelData.security.issues.slice(0, 3).join(", ")}` : modelData.desc ?? ""
        symbol: modelData.security ? "shield" : modelData.critical ? "memory" : kind === "flatpak" ? "layers" : modelData.app ? "apps" : "package_2"
        onClicked: if (kind === "repo") Api.act("package.changelog", { name: modelData.name }, r => root.log = Object.assign({ name: it.modelData.name, u: it.modelData }, r))
        Tag { anchors.verticalCenter: parent.verticalCenter; visible: !!it.modelData.critical; text: it.modelData.critical ?? "" }
        Label { height: 28; text: `${it.modelData.old || "?"}  →  ${it.modelData.new || "newer build"}`; color: Theme.textMuted; font.pixelSize: 11 }
        Label { height: 28; width: 60; horizontalAlignment: Text.AlignRight; text: it.modelData.download ? Api.size(it.modelData.download) : ""; color: Theme.textFaint; font.pixelSize: 11 }
        Toggle { anchors.verticalCenter: parent.verticalCenter; visible: it.selectable; on: root.pick.includes(it.modelData.name); onToggled: root.pick = on ? root.pick.filter(n => n !== it.modelData.name) : [...root.pick, it.modelData.name] }
    }
    Card {
        visible: root.u.repo.length > 0; spacing: 2
        Head { text: `System and applications  ·  ${root.u.repo.length}  ·  ${Api.size(root.u.download)}` }
        Note { text: "These update together. Arch does not support updating only some repository packages: programs could stop matching their libraries."; color: Theme.textFaint; bottomPadding: 6 }
        Repeater { model: root.u.repo; Item_ { kind: "repo" } }
    }
    Card { visible: !!root.log
        Item { width: parent.width; height: 28; Head { text: (root.log?.name ?? "") + " changes" } Chip { anchors.right: parent.right; icon: "close"; onClicked: root.log = null } }
        Note { visible: !root.log?.text; text: "This package has no changelog of its own. Its project and packaging history list the changes."; color: Theme.textFaint }
        Code { visible: !!root.log?.text; width: parent.width; height: 220; text: root.log?.text ?? "" }
        Row { spacing: 6; Repeater { model: [...(root.log?.links ?? []), ...(root.log?.u.security ? [["Security advisory", root.log.u.security.url]] : [])]; Chip { required property var modelData; icon: "open_in_new"; text: modelData[0]; onClicked: Store.openPath(modelData[1]) } } }
    }
    component Chosen: Row { id: ch; property var list: []; property string method; property string key; readonly property var mine: list.map(x => x.name).filter(n => root.pick.includes(n)); spacing: 6; Chip { visible: ch.mine.length > 0; on: true; text: `Update ${ch.mine.length} selected`; onClicked: Api.plan(ch.method, { [ch.key]: ch.mine }) } Chip { text: "Update all"; onClicked: Api.plan(ch.method, { [ch.key]: ch.list.map(x => x.name) }) } }
    Card { visible: root.u.flatpak.length > 0; spacing: 2; Item { width: parent.width; height: 32; Head { text: `Flatpak  ·  ${root.u.flatpak.length}` } Chosen { anchors.right: parent.right; list: root.u.flatpak; method: "flatpak.update"; key: "ids" } } Repeater { model: root.u.flatpak; Item_ { kind: "flatpak"; selectable: true; clickable: false } } }
    Card { visible: root.u.aur.length > 0; spacing: 2; Item { width: parent.width; height: 32; Head { text: `AUR  ·  ${root.u.aur.length}` } Chosen { anchors.right: parent.right; list: root.u.aur; method: "aur.install"; key: "pk" } } Note { text: "Community packages. You see what changed in each recipe before it is built."; color: Theme.textFaint } Repeater { model: root.u.aur; Item_ { kind: "aur"; selectable: true; clickable: false } } }
    Card { visible: root.news.length > 0; spacing: 2; Head { text: "Arch news" } Repeater { model: root.news; Row2 { required property var modelData; x: -8; width: parent.width + 16; symbol: "newspaper"; title: modelData.title; note: modelData.date; onClicked: Store.openPath(modelData.link); Icon { height: 28; name: "open_in_new"; size: 16; color: Theme.textFaint } } } }
}
