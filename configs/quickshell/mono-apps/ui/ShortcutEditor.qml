import QtQuick
import qs.components
import qs.core

Sheet {
    id: root
    property var s: ({})
    property string icon: ""
    property bool terminal: false
    property string category: "Utility"
    property bool pin: false
    open: Nav.shortcut !== null; wide: 620; high: 640
    onDismissed: Nav.shortcut = null
    onOpenChanged: if (open) { s = Nav.shortcut; icon = s.icon ?? ""; terminal = s.terminal ?? false; category = s.category || "Utility"; pin = false; for (const [f, k] of [[name, "name"], [command, "command"], [folder, "folder"], [env, "env"], [comment, "comment"]]) f.input.text = s[k] ?? ""; name.input.forceActiveFocus(); }
    function save(): void { Api.act("shortcut.save", { name: name.current, command: command.current, icon, folder: folder.current.trim(), env: env.current, terminal, category, comment: comment.current, parent: s.parent ?? "" }, r => { if (pin) Api.act("show", { id: r.id, where: "dock", on: true }); Nav.shortcut = null; Nav.say(r.warnings[0] ?? "Shortcut added to the launcher"); }); }
    Column {
        width: parent.width; spacing: 12
        Label { height: 28; text: "New shortcut"; font { family: "Inter Display"; pixelSize: 19; weight: Font.DemiBold } }
        Row { spacing: 14
            Rectangle { width: 64; height: 64; radius: 16; color: im.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border } AppIcon { anchors.centerIn: parent; implicitSize: 44; icon: root.icon || "application-x-executable" } MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.iconFor = { id: "", name: name.current || "the shortcut", pick: p => root.icon = p } } }
            Column { spacing: 6; Field { id: name; width: 480; hint: "Name, for example Private browser" } Field { id: comment; width: 480; hint: "Description (optional)" } } }
        Column { width: parent.width; spacing: 4; Label { text: "Command and arguments"; color: Theme.textMuted; font.pixelSize: 12 } Field { id: command; width: parent.width; hint: "brave --incognito" } Note { text: "Put arguments with spaces in quotes. It is run directly, not through a shell, so pipes and $VARIABLES do not work."; color: Theme.textFaint; font.pixelSize: 11 } }
        Column { width: parent.width; spacing: 4; Label { text: "Start in folder"; color: Theme.textMuted; font.pixelSize: 12 } Field { id: folder; width: parent.width; hint: "~/Projects/site (optional)" } }
        Column { width: parent.width; spacing: 4; Label { text: "Environment variables"; color: Theme.textMuted; font.pixelSize: 12 } Field { id: env; width: parent.width; hint: "NAME=value; OTHER=value (optional)" } }
        Line { title: "Category"; Choice { options: [["Development", "Development"], ["Game", "Gaming"], ["AudioVideo", "Multimedia"], ["Network", "Internet"], ["Office", "Productivity"], ["Utility", "Utility"]]; value: root.category.split(";")[0]; onPicked: v => root.category = v } }
        Line { title: "Run in a terminal"; Toggle { on: root.terminal; onToggled: root.terminal = !root.terminal } }
        Line { title: "Also pin it to the dock"; Toggle { on: root.pin; onToggled: root.pin = !root.pin } }
    }
    Row { anchors { right: parent.right; bottom: parent.bottom } spacing: 8; Chip { implicitHeight: 34; text: "Cancel"; onClicked: root.dismissed() } Chip { implicitHeight: 34; on: true; text: "Create shortcut"; onClicked: root.save() } }
}
