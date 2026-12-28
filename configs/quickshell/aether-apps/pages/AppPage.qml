import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui

// One application: what it is, how it looks, where it shows up, what it needs
Item {
    id: root
    property var a: null
    property var diagnosis: null
    property var files: null
    property var picked: []
    readonly property bool pacman: !!a?.pkg
    readonly property var update: [...Store.updates.repo, ...Store.updates.aur].find(u => u.name === a?.pkg) ?? Store.updates.flatpak.find(u => u.name === a?.id) ?? null
    function load(): void { if (Nav.app) Api.call("app", { id: Nav.app }, r => { a = r; }, e => { Nav.say(e, true); Nav.app = ""; }); }
    function change(method: string, params: var, text: string): void { Api.act(method, params, r => { if (Array.isArray(r) && r.length) Nav.say(r[0]); else if (text) Nav.say(text); load(); }); }
    function edit(key: string, value: string): void { change("entry.change", { id: a.id, fields: { [key]: value.trim() || null } }, "Saved"); }
    function uninstall(unused: bool): void {
        if (a.source === "flatpak") Api.plan("flatpak.uninstall", { ids: [a.id] });
        else if (a.source === "shortcut") Api.act("shortcut.delete", { id: a.id }, () => { Nav.say("Shortcut deleted"); Nav.app = ""; });
        else if (a.source === "appimage") Nav.go("appimages");
        else if (pacman) Api.plan("plan.remove", { pk: [a.pkg], unused });
        else Nav.say("This launcher was not installed by a package. Disable it under Desktop entry.");
    }
    function tabLoad(): void {
        if (Nav.tab === "storage" && !files) Api.call("app.data", { id: Nav.app }, r => files = r);
        if (Nav.tab === "health" && !diagnosis) Api.call("app.diagnose", { id: Nav.app }, r => diagnosis = r);
    }
    Component.onCompleted: { load(); tabLoad(); }
    Connections { target: Nav; function onAppChanged() { root.a = null; root.files = null; root.diagnosis = null; root.picked = []; root.load(); } function onTabChanged() { root.tabLoad(); } }
    Connections { target: Api; function onChanged(what) { root.files = null; root.diagnosis = null; root.load(); root.tabLoad(); } }

    Chip { id: back; icon: "arrow_back"; text: "Back"; onClicked: Nav.app = "" }
    Item {
        id: top
        y: 44; width: root.width; height: 92; visible: root.a !== null
        Rectangle {
            width: 88; height: 88; radius: 20; color: over.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border }
            AppIcon { anchors.centerIn: parent; implicitSize: 64; icon: root.a?.icon ?? "" }
            Rectangle { anchors { right: parent.right; bottom: parent.bottom; margins: 4 } width: 24; height: 24; radius: 12; color: Theme.accent; visible: over.containsMouse; Icon { anchors.centerIn: parent; name: "edit"; size: 14; color: Theme.accentInk } }
            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.iconFor = { id: root.a.id, name: root.a.name } }
        }
        Column {
            x: 106; width: parent.width - x - actions.width - 16; spacing: 4
            Label { width: parent.width; height: 32; text: root.a?.name ?? ""; textFormat: Text.PlainText; font { family: "Inter Display"; pixelSize: 24; weight: Font.DemiBold } }
            Label { width: parent.width; text: root.a?.desc ?? ""; textFormat: Text.PlainText; color: Theme.textMuted }
            Row { spacing: 6; Source { origin: root.a?.source ?? "" } Tag { visible: !!root.a?.version; text: root.a?.version ?? "" } Tag { visible: !!root.a?.critical; text: root.a?.critical ?? ""; strong: true; tint: Theme.red } Tag { visible: !!root.a && !!Store.running[root.a.id]; text: "Running" } Tag { visible: !!root.a?.changed; text: "Customised" } }
        }
        Row {
            id: actions
            anchors.right: parent.right; spacing: 6
            Chip { visible: !!root.update; implicitHeight: 34; on: true; icon: "deployed_code_update"; text: "Update"; onClicked: root.a.source === "aur" ? Api.plan("aur.install", { pk: [root.a.pkg] }) : root.a.source === "flatpak" ? Api.plan("flatpak.update", { ids: [root.a.id] }) : Api.plan("plan.upgrade") }
            Chip { implicitHeight: 34; icon: root.a && Store.running[root.a.id] ? "select_window" : "play_arrow"; text: root.a && Store.running[root.a.id] ? "Show window" : "Open"; onClicked: root.a && Store.running[root.a.id] ? Store.focus(root.a.id) : Store.launch(root.a.id) }
            Chip { implicitHeight: 34; icon: "delete"; danger: true; text: root.a?.source === "shortcut" ? "Delete" : "Uninstall"; onClicked: root.uninstall(false) }
        }
    }
    Flow { id: tabs; y: 152; spacing: 6; width: root.width; visible: root.a !== null
        Repeater { model: [["about", "Information"], ["look", "Personalise"], ["entry", "Desktop entry"], ["needs", "Dependencies"], ["storage", "Storage"], ["health", "Troubleshoot"]]; Chip { required property var modelData; text: modelData[1]; on: Nav.tab === modelData[0]; onClicked: Nav.tab = modelData[0] } } }
    Loader { anchors { fill: parent; topMargin: 192 } active: root.a !== null; sourceComponent: ({ about: cAbout, look: cLook, entry: cEntry, needs: cNeeds, storage: cStorage, health: cHealth })[Nav.tab] }

    Component {
        id: cAbout
        Page {
            Card {
                Head { text: "Information" }
                Fact { title: "Source"; text: `${Api.sources[root.a.source]}${root.a.package?.repo && root.a.source !== "user" ? "  (" + root.a.package.repo + ")" : ""}${root.a.also.length ? "  and also " + root.a.also.map(s => Api.sources[s]).join(", ") : ""}` }
                Fact { title: "Package"; text: root.a.pkg }
                Fact { title: "Version"; text: root.a.version + (root.update ? `  →  ${root.update.new} available` : "") }
                Fact { title: "Installed size"; text: root.a.size ? Api.size(root.a.size) : "" }
                Fact { title: "First installed"; text: Api.when(root.a.installed) }
                Fact { title: "Last updated"; text: Api.when(root.a.updated) }
                Fact { title: "Last used"; text: root.a.used ? `${Api.when(root.a.used)}, ${root.a.count} time${root.a.count === 1 ? "" : "s"} from the dock or launcher` : "" }
                Fact { title: "Licence"; text: (root.a.package?.licence ?? []).join(", ") }
                Fact { title: "Packaged by"; text: root.a.package?.packager ?? "" }
                Fact { title: "Status"; text: root.a.disabled ? "Disabled" : root.a.missing ? "Its program is missing" : root.a.package ? (root.a.package.explicit ? "Installed by you" : "Installed because something else needs it") : "Installed" }
                Row { spacing: 6; Chip { visible: !!root.a.package?.url; icon: "open_in_new"; text: "Website"; onClicked: Store.openPath(root.a.package.url) } Chip { visible: root.pacman; icon: "refresh"; text: "Reinstall"; onClicked: Api.plan("plan.install", { pk: [root.a.pkg], reinstall: true }) } Chip { visible: root.pacman; icon: "delete_sweep"; danger: true; text: "Uninstall with unused dependencies"; onClicked: root.uninstall(true) } Chip { visible: root.a.source === "flatpak"; icon: "lock"; text: "Permissions"; onClicked: { const id = root.a.id; Nav.find("flatpak", id); } } }
            }
            Card { visible: (root.a.package?.history.length ?? 0) > 0; spacing: 4; Head { text: "History" } Repeater { model: (root.a.package?.history ?? []).slice(0, 12); Fact { required property var modelData; title: Api.when(modelData.time); text: `${modelData.action} ${modelData.old && modelData.new ? modelData.old + " → " + modelData.new : modelData.new || modelData.old}` } } }
        }
    }
    Component {
        id: cLook
        Page {
            Card {
                Head { text: "Name and icon" }
                Line { title: "Name"; Field { width: 300; text: root.a.name; onDone: t => root.edit("Name", t) } }
                Line { title: "Description"; Field { width: 300; text: root.a.entry.fields.Comment; hint: "None"; onDone: t => root.edit("Comment", t) } }
                Line { title: "Icon"; note: root.a.entry.changed.includes("Icon") ? "Changed by you" : "The app's own"; Row { spacing: 6; Chip { icon: "image"; text: "Change icon"; onClicked: Nav.iconFor = { id: root.a.id, name: root.a.name } } Chip { visible: root.a.entry.changed.includes("Icon"); icon: "undo"; text: "Original"; onClicked: root.change("icon.set", { id: root.a.id, icon: "" }, "Original icon restored") } } }
                Line { title: "Everything changed here"; visible: root.a.entry.changed.length > 0; note: root.a.entry.changed.join(", "); Chip { icon: "restart_alt"; text: "Restore original"; onClicked: root.change("entry.restore", { id: root.a.id }, "Restored") } }
            }
            Card {
                Head { text: "Where it appears" }
                Note { text: "Each place is separate, and none of them uninstalls anything."; color: Theme.textFaint }
                Repeater {
                    model: [["launcher", "Application launcher", ""], ["search", "Search results", "Found when you type in the launcher"], ["favourite", "Favourites", "First in the launcher"], ["recent", "Recent applications", ""], ["dock", "Dock", ""], ["desktop", "Desktop folder", "This desktop draws no icons on the wallpaper, so you see it in the file manager"]]
                    Line { required property var modelData; title: modelData[1]; note: modelData[2]; Toggle { on: root.a.visibility[modelData[0]]; onToggled: root.change("show", { id: root.a.id, where: modelData[0], on: !on }, "") } }
                }
            }
            Card {
                Head { text: "In the dock" }
                Note { text: "These apply only to the dock. Empty means the same as everywhere else."; color: Theme.textFaint }
                Line { title: "Label"; Field { width: 300; text: root.a.dock.label ?? ""; hint: root.a.name; onDone: t => root.change("dock.edit", { op: "item", id: root.a.id, set: { label: t.trim() } }, "Saved") } }
                Line { title: "Icon"; Row { spacing: 6; Chip { icon: "image"; text: root.a.dock.icon ? "Change dock icon" : "Different icon in the dock"; onClicked: Nav.iconFor = { id: root.a.id, name: root.a.name + " in the dock", dock: true } } Chip { visible: !!root.a.dock.icon; icon: "undo"; onClicked: root.change("dock.edit", { op: "item", id: root.a.id, set: { icon: "" } }, "") } } }
                Line { title: "Extra arguments"; note: "Added when started from the dock"; Field { width: 300; text: root.a.dock.args ?? ""; hint: "for example --new-window"; onDone: t => root.change("dock.edit", { op: "item", id: root.a.id, set: { args: t.trim() } }, "Saved") } }
                Line { title: "Clicking it"; Choice { options: [["", "Shows its window"], ["new", "Always opens a new one"]]; value: root.a.dock.open ?? ""; onPicked: v => root.change("dock.edit", { op: "item", id: root.a.id, set: { open: v } }, "") } }
            }
            Card {
                Head { text: "Launcher groups" }
                Note { visible: !Store.layout.launcher.groups.length && !Store.layout.launcher.folders.length; text: "You have no categories or folders yet. Create them on the Launcher page."; color: Theme.textFaint }
                Flow { width: parent.width; spacing: 6; Repeater { model: [...Store.layout.launcher.groups, ...Store.layout.launcher.folders]; Chip { required property var modelData; icon: modelData.id.startsWith("folder") ? "folder" : modelData.icon; text: modelData.name; on: root.a.groups.includes(modelData.id); onClicked: root.change("launcher.edit", { op: "edit", id: modelData.id, [on ? "remove" : "add"]: root.a.id }, "") } } }
            }
            Card {
                Head { text: "Shortcuts" }
                Note { text: "Extra launchers for this app with their own arguments, folder or name, such as a private window or a project."; color: Theme.textFaint }
                Repeater { model: root.a.shortcuts; Row2 { required property var modelData; x: -8; width: parent.width + 16; icon: modelData.icon || "application-x-executable"; title: modelData.name; note: modelData.exec; onClicked: Nav.open(modelData.id, "look") } }
                Chip { icon: "add"; text: "New shortcut"; onClicked: Nav.shortcut = { parent: root.a.id, name: root.a.name + " ", icon: root.a.icon, command: root.a.exec.replace(/\s*%[a-zA-Z]/g, ""), category: root.a.categories.join(";") } }
            }
        }
    }
    Component {
        id: cEntry
        Page {
            id: entry
            readonly property var e: root.a.entry
            Card {
                Head { text: "Desktop entry" }
                Note { text: entry.e.packaged ? `The packaged file ${entry.e.packaged} is never changed. Your version is kept in ~/.local/share/applications and survives updates.` : `Your own file: ${Store.home(entry.e.path)}. The original is kept until you restore it.`; color: Theme.textFaint }
                Repeater { model: [...entry.e.errors.map(t => ["error", t]), ...entry.e.warnings.map(t => ["info", t])]; Item { required property var modelData; width: parent.width; height: n.implicitHeight; Icon { name: modelData[0]; size: 16; color: modelData[0] === "error" ? Theme.red : Theme.textMuted } Note { id: n; x: 26; width: parent.width - 26; text: modelData[1] } } }
                Repeater {
                    model: [["Name", "Name"], ["GenericName", "Generic name"], ["Comment", "Description"], ["Exec", "Command and arguments"], ["Path", "Working folder"], ["Icon", "Icon name or file"], ["Categories", "Categories"], ["Keywords", "Search words"], ["StartupWMClass", "Window class"], ["MimeType", "File types"]]
                    Line { id: l; required property var modelData; title: modelData[1]; note: entry.e.changed.includes(modelData[0]) ? "Original: " + (entry.e.original[modelData[0]] || "empty") : ""
                        Row { spacing: 6; Chip { visible: entry.e.changed.includes(l.modelData[0]); icon: "undo"; onClicked: root.edit(l.modelData[0], "") } Field { width: Math.min(460, entry.width * 0.5); height: 30; text: entry.e.fields[l.modelData[0]]; hint: "Empty"; onDone: t => root.edit(l.modelData[0], t) } } }
                }
                Repeater { model: [["Terminal", "Run in a terminal"], ["StartupNotify", "Show that it is starting"], ["NoDisplay", "Leave out of every menu"], ["Hidden", "Disable this entry"]]; Line { required property var modelData; title: modelData[1]; note: modelData[0]; Toggle { on: entry.e.fields[modelData[0]] === "true"; onToggled: root.change("entry.change", { id: root.a.id, fields: { [modelData[0]]: on ? "false" : "true" } }, "Saved") } } }
                Row { spacing: 6
                    Chip { icon: "content_copy"; text: "Duplicate"; onClicked: Nav.shortcut = { parent: root.a.id, name: root.a.name + " copy", icon: root.a.icon, command: root.a.exec.replace(/\s*%[a-zA-Z]/g, ""), folder: entry.e.fields.Path, terminal: entry.e.fields.Terminal === "true", category: root.a.categories.join(";"), comment: root.a.desc } }
                    Chip { visible: entry.e.changed.length > 0; icon: "restart_alt"; text: "Restore original"; onClicked: root.change("entry.restore", { id: root.a.id }, "Restored") } }
            }
            Card { Head { text: "File" } Code { width: parent.width; height: 260; text: entry.e.text } }
        }
    }
    component Packages: Flow { property var list: []; property string none: "None"; width: parent.width; spacing: 6; Label { visible: !parent.list.length; text: parent.none; color: Theme.textFaint; font.pixelSize: 12 } Repeater { model: parent.list; Chip { required property string modelData; text: modelData; onClicked: Nav.find("packages", modelData.split(/[<>=:]/)[0]) } } }
    Component {
        id: cNeeds
        Page {
            Card { Head { text: "Needs" } Packages { list: root.a.package?.depends ?? []; none: root.pacman ? "None" : "Not installed by pacman, so there is no dependency list" } }
            Card { visible: root.pacman; Head { text: "Needed by" } Packages { list: root.a.package?.requiredBy ?? []; none: "Nothing. It can be removed on its own." } }
            Card { visible: root.pacman; Head { text: "Optional extras it can use" } Repeater { model: root.a.package?.optdepends ?? []; Fact { required property string modelData; title: modelData.split(":")[0]; text: modelData.split(":").slice(1).join(":").trim() || " " } } }
            Card { visible: root.pacman; Head { text: "Related packages" } Packages { list: root.a.related } }
        }
    }
    Component {
        id: cStorage
        Page {
            Card { Head { text: "Program" } Fact { title: "Installed size"; text: root.a.size ? Api.size(root.a.size) : "Unknown" } Fact { title: "System settings"; text: (root.a.package?.backup ?? []).join("\n") } }
            Card {
                Head { text: "Settings and data in your home folder" }
                Note { text: root.files === null ? "Looking…" : root.files.length ? "Found by name, so check them before choosing. Caches are made again; settings and data are yours. Uninstalling never touches any of this." : "Nothing with this app's name was found."; color: Theme.textFaint }
                Repeater { model: root.files ?? []; Row2 { id: d; required property var modelData; x: -8; width: parent.width + 16; symbol: modelData.folder ? "folder" : "description"; title: Store.home(modelData.path); note: modelData.kind + (modelData.private ? "  ·  may hold sign-ins, profiles or saved games" : ""); onClicked: Store.openPath(modelData.path)
                    Label { height: 28; text: Api.size(d.modelData.size); color: Theme.textMuted; font.pixelSize: 12 } Toggle { anchors.verticalCenter: parent.verticalCenter; on: root.picked.includes(d.modelData.path); onToggled: root.picked = on ? root.picked.filter(p => p !== d.modelData.path) : [...root.picked, d.modelData.path] } } }
                Chip { visible: root.picked.length > 0; danger: true; icon: "delete"; text: `Move ${root.picked.length} to the rubbish bin`; onClicked: Api.plan("plan.data", { app: root.a.id, paths: root.picked }) }
            }
        }
    }
    Component {
        id: cHealth
        Page {
            Empty { visible: !root.diagnosis; busy: true; icon: "progress_activity"; text: "Checking" ; anchors.horizontalCenter: parent.horizontalCenter }
            Card { visible: !!root.diagnosis; spacing: 4; Repeater { model: root.diagnosis?.checks ?? []; Check { required property var modelData; c: modelData; onFix: Api.plan("plan.install", { pk: [root.a.pkg], reinstall: true }) } } }
            Card { visible: !!root.diagnosis; Head { text: "Messages from the last two days" } Note { visible: !root.diagnosis?.log.length; text: "None recorded."; color: Theme.textFaint } Code { visible: (root.diagnosis?.log.length ?? 0) > 0; width: parent.width; height: 280; follow: true; text: (root.diagnosis?.log ?? []).join("\n") } }
        }
    }
}
