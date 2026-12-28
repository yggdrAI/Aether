import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var list: []
    property string sel: ""
    function got(r: var): void { list = r; }
    Component.onCompleted: Api.call("startup", null, got)
    Card {
        Item { width: parent.width; height: 28; Head { text: "Add to startup" } Chip { anchors.right: parent.right; icon: add.open ? "expand_less" : "add"; text: "Choose an app"; onClicked: add.open = !add.open } }
        AppPicker { id: add; width: parent.width; exclude: root.list.filter(x => x.kind === "xdg").map(x => x.key.slice(4)); onPicked: id => Api.act("startup.add", { id }, r => { root.got(r); add.open = false; Nav.say("Starts the next time you log in"); }) }
        Row { spacing: 6; Field { id: nn; width: 170; hint: "Name" } Field { id: nc; width: 340; hint: "Or a command, for example syncthing --no-browser" } Chip { implicitHeight: 32; icon: "add"; text: "Add command"; onClicked: Api.act("startup.add", { name: nn.current, command: nc.current }, r => { root.got(r); nn.input.text = ""; nc.input.text = ""; Nav.say("Starts the next time you log in"); }) } }
    }
    component Kind: Card {
        id: k
        property string name
        property string about
        property string kind
        readonly property var rows: root.list.filter(x => x.kind === kind)
        visible: rows.length > 0; spacing: 2
        Head { text: k.name }
        Note { text: k.about; color: Theme.textFaint; bottomPadding: 4 }
        Repeater {
            model: k.rows
            Column {
                id: it
                required property var modelData
                width: parent.width
                Row2 { x: -8; width: parent.width + 16; icon: it.modelData.icon; symbol: it.modelData.kind === "service" ? "settings_applications" : it.modelData.kind === "hypr" ? "terminal" : "apps"; title: it.modelData.name; note: [it.modelData.note, it.modelData.command || it.modelData.desc].filter(v => v).join("  ·  "); onClicked: root.sel = root.sel === it.modelData.key ? "" : it.modelData.key
                    Icon { height: 28; visible: it.modelData.locked; name: "lock"; size: 16; color: Theme.textFaint } Toggle { anchors.verticalCenter: parent.verticalCenter; on: it.modelData.on; opacity: it.modelData.locked ? 0.35 : 1; onToggled: Api.act("startup.toggle", { key: it.modelData.key, on: !on }, r => { root.got(r); Nav.say("Applies the next time you log in"); }) } }
                Column { x: 40; width: parent.width - 40; visible: root.sel === it.modelData.key; spacing: 6; bottomPadding: 10
                    Fact { title: "Location"; text: Store.home(it.modelData.path) } Fact { visible: it.modelData.locked; title: "Command"; text: it.modelData.command }
                    Line { visible: !it.modelData.locked && it.modelData.kind !== "service"; title: "Command and arguments"; Field { width: 420; text: it.modelData.command; onDone: t => Api.act("startup.edit", { key: it.modelData.key, command: t }, r => { root.got(r); Nav.say("Saved"); }) } }
                    Row { spacing: 6; Chip { icon: "description"; text: "Open file"; onClicked: Store.openPath(it.modelData.path.replace(/:\d+$/, "")) } Chip { visible: it.modelData.removable; danger: true; icon: "delete"; text: "Remove"; onClicked: Api.act("startup.remove", { key: it.modelData.key }, root.got) } } }
            }
        }
    }
    Kind { kind: "xdg"; name: "Applications"; about: "From ~/.config/autostart and /etc/xdg/autostart. System files are never changed; switching one off adds your own copy." }
    Kind { kind: "hypr"; name: "Hyprland"; about: "Commands in ~/.config/hypr/config/autostart.lua. Only the chosen line is changed, after a backup and a syntax check. The desktop's own lines are locked." }
    Kind { kind: "service"; name: "Background services"; about: "Your systemd services. The ones the desktop needs are locked." }
    Card { Head { text: "Permissions" } Note { text: "Only Flatpak apps have permissions that can be switched, because only they run in a sandbox. Programs from pacman, the AUR and AppImages run with your full rights: they can read your files, use the network, camera and microphone, and stay in the background. No setting here could honestly change that. If you want an app restricted, install its Flatpak version." } Chip { icon: "lock"; text: "Flatpak permissions"; onClicked: Nav.go("flatpak") } }
}
