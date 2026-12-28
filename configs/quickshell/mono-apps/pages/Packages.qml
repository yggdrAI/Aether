import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

// Every package, with or without an application
Item {
    id: root
    property var all: []
    property var found: null
    property string filter: "all"
    property string name: ""
    property var p: null
    property string part: "info"
    property var extra: null    // files, tree or check result
    property var pick: []
    readonly property var tests: ({ all: p => true, explicit: p => p.explicit, dep: p => !p.explicit, orphan: p => p.orphan, critical: p => p.critical, foreign: p => p.repo === "foreign" })
    readonly property var shown: { if (filter === "repos") return found ?? []; const q = find.current.trim().toLowerCase().split(/\s+/).filter(w => w), t = tests[filter]; return all.filter(p => t(p) && q.every(w => p.name.includes(w) || p.desc.toLowerCase().includes(w))); }
    function load(): void { Api.call("packages", null, r => all = r); if (name) open(name); }
    function open(n: string): void { Api.call("package", { name: n }, r => { name = n; p = r; extra = null; part = "info"; }, e => { name = ""; p = null; Nav.say(e, true); }); }
    function view(what: string): void {
        part = what; extra = null; const n = name, set = r => { if (name === n && part === what) extra = r; };
        if (what === "files") Api.act("package.files", { name }, r => set(r.filter(f => !f.endsWith("/")).join("\n") || "No files"));
        if (what === "tree") Api.act("package.tree", { name }, set);
        if (what === "back") Api.act("package.tree", { name, back: true }, set);
        if (what === "check") Api.act("package.verify", { name }, r => set((r.files.map(f => `${f.path}: ${f.text}${f.config ? " (configuration, normal)" : ""}`).join("\n") + "\n\n" + r.summary).trim()));
    }
    Component.onCompleted: { if (Nav.search) { find.input.text = Nav.search; open(Nav.search); Nav.search = ""; } load(); }
    Connections { target: Api; function onChanged() { root.load(); } }
    Timer { id: typing; interval: 160; onTriggered: if (root.filter === "repos") Api.call("package.search", { q: find.current }, r => root.found = r) }
    onFilterChanged: typing.restart()
    Column {
        id: head
        width: parent.width - 372; spacing: 8
        Row { spacing: 6; Field { id: find; width: Math.min(300, head.width - 180); height: 32; icon: "search"; hint: root.filter === "repos" ? "Search the repositories" : "Search packages"; input.onTextChanged: typing.restart() } Field { width: 170; height: 32; icon: "draft"; hint: "Who owns /usr/bin/…"; onDone: t => { if (t.trim()) Api.act("package.owner", { path: t.trim() }, r => { Nav.say(`${r.path} belongs to ${r.name}`); root.open(r.name); }); } } }
        Flow { width: parent.width; spacing: 6; Repeater { model: [["all", "Installed"], ["explicit", "Installed by you"], ["dep", "Dependencies"], ["orphan", "Orphaned"], ["critical", "System critical"], ["foreign", "Not in a repository"], ["repos", "All in repositories"]]; Chip { required property var modelData; text: modelData[1]; on: root.filter === modelData[0]; onClicked: root.filter = modelData[0] } } }
        Item { width: parent.width; height: 28; Label { height: 28; text: `${root.shown.length.toLocaleString(Qt.locale(), "f", 0)} packages`; color: Theme.textFaint; font.pixelSize: 12 }
            Row { anchors.right: parent.right; spacing: 6; Chip { visible: root.filter === "orphan" && root.shown.length > 0; icon: "cleaning_services"; text: "Clean up orphans"; onClicked: Api.plan("plan.orphans") } Chip { visible: root.pick.length > 0; danger: true; text: `Remove ${root.pick.length}`; onClicked: Api.plan("plan.remove", { pk: root.pick }) } Chip { visible: root.pick.length > 0; icon: "close"; onClicked: root.pick = [] } } }
    }
    ListView {
        id: list
        anchors { top: head.bottom; topMargin: 6; bottom: parent.bottom } width: head.width; clip: true; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
        model: ScriptModel { values: root.shown; objectProp: "name" }
        delegate: Row2 { id: r; required property var modelData; width: list.width - 8; height: 46; title: modelData.name; note: modelData.desc || " "; chosen: root.name === modelData.name || root.pick.includes(modelData.name)
            onClicked: e => { if (e.modifiers & Qt.ControlModifier && root.filter !== "repos") root.pick = root.pick.includes(modelData.name) ? root.pick.filter(n => n !== modelData.name) : [...root.pick, modelData.name]; else root.open(modelData.name); }
            Tag { anchors.verticalCenter: parent.verticalCenter; visible: !!r.modelData.critical; text: r.modelData.critical ?? ""; strong: true; tint: Theme.textMuted }
            Tag { anchors.verticalCenter: parent.verticalCenter; visible: r.modelData.orphan ?? false; text: "Orphaned" } Tag { anchors.verticalCenter: parent.verticalCenter; visible: root.filter === "repos" && r.modelData.isInstalled; text: "Installed" }
            Source { anchors.verticalCenter: parent.verticalCenter; visible: list.width > 520; origin: r.modelData.origin } Label { height: 28; width: 58; horizontalAlignment: Text.AlignRight; text: Api.size(r.modelData.size); color: Theme.textMuted; font.pixelSize: 11 } }
    }
    Scroll { view: list }
    Rectangle {
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 356; radius: 18; color: Theme.surface; border { width: 1; color: Theme.border }
        Empty { anchors.centerIn: parent; width: 260; visible: !root.p; icon: "package_2"; text: "Choose a package. Hold Ctrl and click to choose several." }
        Page {
            anchors { fill: parent; margins: 16; rightMargin: 8 } visible: !!root.p
            Label { width: parent.width; text: root.p?.name ?? ""; font { pixelSize: 18; weight: Font.DemiBold } }
            Note { text: root.p?.desc ?? "" }
            Flow { width: parent.width; spacing: 6; Source { origin: root.p?.origin ?? "" } Tag { visible: !!root.p?.isInstalled; text: root.p?.explicit ? "Installed by you" : "Dependency" } Tag { visible: !!root.p?.orphan; text: "Orphaned" } Tag { visible: !!root.p?.critical; text: root.p?.critical ?? ""; strong: true; tint: Theme.red } }
            Flow { width: parent.width; spacing: 6
                Chip { visible: !!root.p && !root.p.isInstalled; on: true; icon: "download"; text: "Install"; onClicked: Api.plan("plan.install", { pk: [root.name] }) }
                Chip { visible: !!root.p?.isInstalled; icon: "delete"; danger: true; text: "Remove"; onClicked: Api.plan("plan.remove", { pk: [root.name] }) }
                Chip { visible: !!root.p?.isInstalled; danger: true; text: "With unused dependencies"; onClicked: Api.plan("plan.remove", { pk: [root.name], unused: true }) }
                Chip { visible: !!root.p?.isInstalled; text: root.p?.explicit ? "Mark as dependency" : "Mark as installed by you"; onClicked: Api.plan("plan.reason", { pk: [root.name], explicit: !root.p.explicit }) }
                Chip { visible: !!root.p?.url; icon: "open_in_new"; onClicked: Store.openPath(root.p.url) } }
            Choice { width: parent.width; visible: !!root.p?.isInstalled; value: root.part; options: [["info", "Details"], ["tree", "Needs"], ["back", "Needed by"], ["files", "Files"], ["check", "Verify"]]; onPicked: v => root.view(v) }
            Code { visible: root.part !== "info"; width: parent.width; height: 420; wrap: false; text: root.extra ?? "Reading…" }
            Column { visible: root.part === "info"; width: parent.width; spacing: 2
                Fact { title: "Version"; text: (root.p?.version ?? "") + (root.p?.available && root.p.available !== root.p.version ? `  (${root.p.available} available)` : "") } Fact { title: "Repository"; text: root.p?.repo ?? "" } Fact { title: "Installed size"; text: root.p ? Api.size(root.p.size) : "" } Fact { title: "Download"; text: root.p?.download ? Api.size(root.p.download) : "" }
                Fact { title: "Installed"; text: root.p?.isInstalled ? Api.when(root.p.first || root.p.installed) : "" } Fact { title: "Last updated"; text: root.p?.isInstalled ? Api.when(root.p.installed) : "" } Fact { title: "Licence"; text: (root.p?.licence ?? []).join(", ") } Fact { title: "Packaged by"; text: root.p?.packager ?? "" } Fact { title: "Provides"; text: (root.p?.provides ?? []).slice(0, 12).join(", ") } }
            component Links: Column { id: ln; property string title; property var list: []; visible: list.length > 0 && root.part === "info"; width: parent?.width ?? 0; spacing: 6; Head { text: `${ln.title}  ·  ${ln.list.length}` } Flow { width: parent.width; spacing: 5; Repeater { model: ln.list.slice(0, 60); Chip { required property string modelData; implicitHeight: 24; text: modelData.split(":")[0]; onClicked: root.open(root.p.resolved?.[modelData] || modelData.split(/[<>=:]/)[0]) } } } }
            Links { title: "Needs"; list: root.p?.depends ?? [] }
            Links { title: "Needed by"; list: root.p?.requiredBy ?? [] }
            Links { title: "Optional for"; list: root.p?.optionalFor ?? [] }
            Links { title: "Optional extras"; list: root.p?.optdepends ?? [] }
            Column { visible: (root.p?.history?.length ?? 0) > 0 && root.part === "info"; width: parent.width; spacing: 2; Head { text: "History" } Repeater { model: (root.p?.history ?? []).slice(0, 10); Fact { required property var modelData; title: Api.when(modelData.time); text: `${modelData.action} ${modelData.new || modelData.old}` } } }
        }
    }
}
