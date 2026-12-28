import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var f: null
    property var p: null
    function load(): void { Api.call("flatpak", null, r => f = r); }
    function open(id: string): void { Api.act("flatpak.permissions", { id }, r => { p = r; contentY = 0; }); }
    function put(method: string, params: var): void { Api.act(method, Object.assign({ id: p.id }, params), r => { p = r; Nav.say("Saved. It applies the next time the app starts."); }); }
    Component.onCompleted: { load(); if (Nav.search) { open(Nav.search); Nav.search = ""; } }
    Connections { target: Api; function onChanged() { root.load(); } }
    Card {
        visible: root.f !== null && !root.f.there
        Head { text: "Flatpak is not installed" }
        Note { text: "Flatpak apps run in a sandbox and update separately from the system. Setting it up installs the flatpak package from the official repositories and adds Flathub, its main store." }
        Chip { implicitHeight: 34; on: true; icon: "download"; text: "Set up Flatpak"; onClicked: Api.plan("plan.setup", { what: "flatpak" }) }
    }
    Row { visible: root.f?.there ?? false; spacing: 6; Chip { icon: "explore"; text: "Browse Flathub"; onClicked: Nav.go("discover") } Chip { icon: "deployed_code_update"; text: "Update all"; onClicked: Api.plan("flatpak.update", {}) } Chip { icon: "cleaning_services"; text: "Remove unused runtimes"; onClicked: Api.plan("flatpak.unused") } Chip { icon: "build"; text: "Repair"; onClicked: Api.plan("flatpak.repair") } }
    Card {
        visible: !!root.p; spacing: 4
        Item { width: parent.width; height: 32; Head { text: "Permissions of " + (root.f?.apps.find(a => a.id === root.p?.id)?.name || root.p?.id || "") } Row { anchors.right: parent.right; spacing: 6; Chip { visible: root.p?.changed ?? false; icon: "restart_alt"; text: "Original permissions"; onClicked: root.put("flatpak.reset", {}) } Chip { icon: "close"; onClicked: root.p = null } } }
        Note { text: "Changes are yours only and can be undone. Taking something away can break part of the app; giving something risky weakens its sandbox."; color: Theme.textFaint; bottomPadding: 6 }
        Repeater { model: [["camera", "Camera", "Through the desktop's permission questions"], ["microphone", "Microphone", "Through the desktop's permission questions. Sound access below also allows recording"], ["background", "Run in the background", "Keep running with no window open"]]
            Line { required property var modelData; title: modelData[1]; note: modelData[2]; visible: !!root.p; Choice { options: [["ask", "Ask"], ["yes", "Allow"], ["no", "Deny"]]; value: root.p?.portals[modelData[0]] ?? "ask"; onPicked: v => root.put("flatpak.portal", { key: modelData[0], value: v }) } } }
        Repeater {
            model: root.p?.list ?? []
            Line { id: l; required property var modelData; title: modelData.label; note: modelData.why; Row { spacing: 8; Tag { anchors.verticalCenter: parent.verticalCenter; visible: l.modelData.risk; text: "Risky"; strong: l.modelData.on; tint: Theme.red } Tag { anchors.verticalCenter: parent.verticalCenter; visible: l.modelData.on !== l.modelData.default; text: "Changed" } Toggle { anchors.verticalCenter: parent.verticalCenter; on: l.modelData.on; onToggled: { if (!on && l.modelData.risk && root.sure !== l.modelData.key) { root.sure = l.modelData.key; Nav.say(`${l.modelData.label}: ${l.modelData.why}. Click again to allow it.`, true); return; } root.sure = ""; root.put("flatpak.set", { key: l.modelData.key, on: !on }); } } } }
        }
    }
    property string sure: ""
    component Listed: Row2 { id: l; required property var modelData; property bool runtime: false; x: -8; width: parent.width + 16; symbol: runtime ? "deployed_code" : "layers"; title: modelData.name || modelData.id; note: `${modelData.id}  ·  ${modelData.version || modelData.branch}  ·  ${modelData.origin}`; clickable: !runtime; onClicked: root.open(modelData.id)
        Label { height: 28; text: Api.size(l.modelData.size); color: Theme.textMuted; font.pixelSize: 11 } Chip { visible: !l.runtime; icon: "lock"; text: "Permissions"; onClicked: root.open(l.modelData.id) } Chip { visible: !l.runtime; icon: "delete"; danger: true; onClicked: Api.plan("flatpak.uninstall", { ids: [l.modelData.id] }) } Chip { visible: !l.runtime && !!l.modelData.data; danger: true; text: "With its data"; onClicked: Api.plan("flatpak.uninstall", { ids: [l.modelData.id], data: true }) } }
    Card { visible: root.f?.there ?? false; spacing: 2; Head { text: "Applications" } Note { visible: !root.f?.apps.length; text: "None installed yet."; color: Theme.textFaint } Repeater { model: root.f?.apps ?? []; Listed {} } }
    Card { visible: (root.f?.runtimes.length ?? 0) > 0; spacing: 2; Head { text: "Runtimes" } Note { text: "Shared parts the applications need."; color: Theme.textFaint } Repeater { model: root.f?.runtimes ?? []; Listed { runtime: true } } }
    Card {
        visible: root.f?.there ?? false; spacing: 2; Head { text: "Sources" }
        Repeater { model: root.f?.remotes ?? []; Row2 { id: rm; required property var modelData; x: -8; width: parent.width + 16; clickable: false; symbol: "dns"; title: modelData.title || modelData.name; note: modelData.url; Chip { icon: "delete"; danger: true; onClicked: Api.plan("flatpak.removeRemote", { name: rm.modelData.name }) } } }
        Row { spacing: 6; topPadding: 8; Field { id: rn; width: 130; hint: "Name" } Field { id: ru; width: 340; hint: "https://…/repo.flatpakrepo" } Chip { implicitHeight: 32; icon: "add"; text: "Add source"; onClicked: Api.plan("flatpak.addRemote", { name: rn.current.trim(), url: ru.current.trim() }) } }
    }
}
