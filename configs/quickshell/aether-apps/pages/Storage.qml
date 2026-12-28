import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var s: null
    property var pick: []
    function load(): void { Api.call("storage", null, r => s = r, e => Nav.say(e, true)); }
    Component.onCompleted: load()
    Connections { target: Api; function onChanged() { root.pick = []; root.load(); } }
    function clean(key: string): void { if (key === "pkgcache") Api.plan("plan.cache", { mode: s.packageCache.old ? "old" : "gone" }); else if (key === "orphans") Api.plan("plan.orphans"); else if (key === "logs") Api.plan("plan.logs"); else if (key === "trash") Api.plan("plan.trash"); else if (key === "caches") contentY = Math.min(contentHeight - height, caches.y); }
    Empty { visible: !root.s; anchors.horizontalCenter: parent.horizontalCenter; topPadding: 80; busy: true; icon: "progress_activity"; text: "Measuring" }
    Card {
        visible: !!root.s
        Item { width: parent.width; height: 34; Label { height: 34; text: root.s ? `${Api.size(root.s.disk.free)} free` : ""; font { family: "Inter Display"; pixelSize: 24; weight: Font.DemiBold } } Label { anchors.right: parent.right; height: 34; color: Theme.textMuted; text: root.s ? `${Api.size(root.s.disk.used)} of ${Api.size(root.s.disk.total)} used` : "" } }
        Rectangle { width: parent.width; height: 10; radius: 5; color: Theme.surfaceHover; Rectangle { height: 10; radius: 5; color: Theme.accent; width: root.s ? parent.width * root.s.disk.used / root.s.disk.total : 0; Behavior on width { NumberAnimation { duration: Theme.slow } } } }
        Bars { width: parent.width; clickable: true; rows: (root.s?.parts ?? []).filter(p => p.size > 0); onPicked: r => ({ apps: () => Nav.go("apps"), system: () => Nav.go("packages"), flatpak: () => Nav.go("flatpak"), runtimes: () => Nav.go("flatpak"), appimages: () => Nav.go("appimages") })[r.key] ? Nav.go(({ apps: "apps", system: "packages", appimages: "appimages" })[r.key] ?? "flatpak") : root.clean(r.key) }
        Note { text: "Program sizes are before the disk's compression, so the real use is lower."; color: Theme.textFaint }
    }
    Card { visible: (root.s?.tips.length ?? 0) > 0; spacing: 2; Head { text: "Safe to clear" } Repeater { model: root.s?.tips ?? []; Row2 { id: t; required property var modelData; x: -8; width: parent.width + 16; symbol: "lightbulb"; title: modelData.text; onClicked: root.clean(modelData.key); Chip { text: "Review"; onClicked: root.clean(t.modelData.key) } } } }
    Card {
        visible: !!root.s; Head { text: "Package cache" }
        Note { text: root.s ? `${root.s.packageCache.count} downloaded packages, ${Api.size(root.s.packageCache.size)}. They let you go back to an earlier version without a download.` : "" }
        Row { spacing: 6; Chip { text: `Keep the newest ${root.s?.packageCache.keep ?? 2} versions`; onClicked: Api.plan("plan.cache", { mode: "old" }) } Chip { text: "Remove those of uninstalled packages"; onClicked: Api.plan("plan.cache", { mode: "gone" }) } Chip { danger: true; text: "Remove all"; onClicked: Api.plan("plan.cache", { mode: "all" }) } }
    }
    Card {
        id: caches
        visible: (root.s?.caches.length ?? 0) > 0; spacing: 2
        Item { width: parent.width; height: 30; Head { text: "Application caches" } Chip { anchors.right: parent.right; visible: root.pick.length > 0; on: true; text: `Clear ${root.pick.length}, ${Api.size((root.s?.caches ?? []).filter(c => root.pick.includes(c.name)).reduce((a, c) => a + c.size, 0))}`; onClicked: Api.plan("plan.caches", { pick: root.pick }) } }
        Note { text: "Temporary copies that apps make again. No settings, profiles or documents."; color: Theme.textFaint }
        Repeater { model: root.s?.caches ?? []; Row2 { id: c; required property var modelData; x: -8; width: parent.width + 16; symbol: "folder"; title: modelData.name; note: modelData.running ? "In use now. Close the program first." : modelData.hint; onClicked: Store.openPath(modelData.path); Label { height: 28; text: Api.size(c.modelData.size); color: Theme.textMuted; font.pixelSize: 12 } Toggle { anchors.verticalCenter: parent.verticalCenter; enabled: !c.modelData.running; opacity: enabled ? 1 : 0.3; on: root.pick.includes(c.modelData.name); onToggled: if (enabled) root.pick = on ? root.pick.filter(n => n !== c.modelData.name) : [...root.pick, c.modelData.name] } } }
    }
    Card { visible: (root.s?.data.length ?? 0) > 0; spacing: 2; Head { text: "Application settings and data" } Note { text: "Yours: sign-ins, profiles, saved games, projects. Shown for information. To remove an app's data, open the app and choose Storage."; color: Theme.textFaint } Repeater { model: (root.s?.data ?? []).filter(d => d.size > 1e6).sort((a, b) => b.size - a.size); Row2 { id: d; required property var modelData; x: -8; width: parent.width + 16; symbol: "folder_managed"; title: Store.home(modelData.path); onClicked: Store.openPath(modelData.path); Label { height: 28; text: Api.size(d.modelData.size); color: Theme.textMuted; font.pixelSize: 12 } } } }
    Row { visible: !!root.s; width: parent.width; spacing: 12
        Card { width: (parent.width - 12) / 2; spacing: 4; Head { text: "Largest applications" } Bars { width: parent.width; icons: true; clickable: true; rows: (root.s?.largestApps ?? []).slice(0, 12); onPicked: r => Nav.open(r.id, "storage") } }
        Card { width: (parent.width - 12) / 2; spacing: 4; Head { text: "Largest packages" } Bars { width: parent.width; clickable: true; rows: (root.s?.largestPackages ?? []).slice(0, 12); onPicked: r => Nav.find("packages", r.name) } } }
    Card { visible: !!root.s; Head { text: "Everything else" }
        Line { title: "System logs"; note: root.s ? Api.size(root.s.logs) : ""; Chip { text: "Shorten to 200 MB"; onClicked: root.clean("logs") } } Line { title: "Rubbish bin"; note: root.s ? Api.size(root.s.trash) : ""; Chip { danger: true; text: "Empty"; onClicked: root.clean("trash") } }
        Line { title: "Your temporary files"; note: root.s ? `${root.s.temporary.count} items, ${Api.size(root.s.temporary.size)}. Cleared by the system at restart or after a while, and often in use, so they are left alone here.` : "" } Line { title: "Crash reports"; note: root.s ? `${Api.size(root.s.crashes)}. The system limits and clears these by itself.` : "" } }
}
