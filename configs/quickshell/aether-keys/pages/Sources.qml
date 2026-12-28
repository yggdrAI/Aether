import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var list: []
    Component.onCompleted: Api.call("sources", null, r => list = r)
    Repeater {
        model: [["Hyprland", "Read from the running Hyprland: every file of your configuration is noted while it loads, including the ones it brings in, so this is what is really active."], ["Desktop", "Other parts of the desktop that could use keys."], ["Applications", "Only what each application publishes."]]
        Card { id: g; required property var modelData; spacing: 2; visible: root.list.length > 0; Head { text: g.modelData[0] } Note { text: g.modelData[1]; color: Theme.textFaint; bottomPadding: 4 }
            Repeater { model: root.list.filter(x => x.group === g.modelData[0]); Item { id: s; required property var modelData; width: parent.width; height: Math.max(28, n.implicitHeight + 10); Icon { y: 5; height: 18; name: s.modelData.state === "ok" ? "check" : "remove"; size: 16; color: s.modelData.state === "ok" ? Theme.accent : Theme.textFaint } Label { x: 28; width: 300; height: 28; elide: Text.ElideMiddle; text: s.modelData.name; font.pixelSize: 12 } Note { id: n; x: 340; y: 5; width: parent.width - 340; text: s.modelData.note } } } }
    }
    Card { Head { text: "Limits" } Note { text: "Wayland does not let a program watch the keyboard while another window has the focus, and Aether Keys does not try. Applications that keep their shortcuts to themselves are listed as such under Applications, not guessed. Aether Keys has no background service: it runs while its window is open, and your shortcuts keep working without it." } }
}
