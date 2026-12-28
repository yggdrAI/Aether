import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var r: null
    property string key: ""
    function look(combo: string): void { const at = combo.lastIndexOf("+"); key = combo.slice(at + 1); board.mods = at < 0 ? [] : combo.slice(0, at).split("+"); Api.call("look", { keys: combo }, x => r = x); }
    Component.onCompleted: cap.start()
    Capture { id: cap; width: parent.width; implicitHeight: 120; stay: true; shown: root.r?.ok ? [[root.r.caps]] : []; hint: "Click here to listen again"; onGot: c => root.look(c) }
    Note { text: cap.listening ? "Nothing you press here is carried out. Hyprland pauses its shortcuts for this window only, and only while it has the focus. Aether Keys cannot see keys pressed in other windows, and does not try to." : "Not listening. Desktop shortcuts work as usual."; color: Theme.textFaint }
    Card {
        visible: !!root.r; spacing: 6
        Row { spacing: 10; Icon { height: 28; size: 22; name: !root.r?.ok ? "help" : root.r.system.length || root.r.desktop.length > 1 ? "error" : root.r.desktop.length ? "check_circle" : "radio_button_unchecked"; color: root.r?.desktop.length > 1 || root.r?.desktop.some(d => d.problem) ? Theme.red : Theme.accent }
            Label { height: 28; font { pixelSize: 15; weight: Font.DemiBold } text: !root.r?.ok ? "This key is unknown" : root.r.desktop.length > 1 ? `${root.r.say} does ${root.r.desktop.length} things at once` : root.r.desktop.length ? `${root.r.say} is registered` : root.r.system.length ? `${root.r.say} belongs to the system` : `${root.r.say} is free on the desktop` } }
        Repeater { model: [...(root.r?.desktop ?? []), ...(root.r?.system ?? [])]; Row2 { id: d; required property var modelData; x: -8; width: parent.width + 16; symbol: Store.icons[modelData.cat] ?? "bolt"; title: modelData.name + (modelData.problem ? ".  " + modelData.problem : ""); note: [modelData.handler, modelData.file ? modelData.file.split("/").pop() + ", line " + modelData.line : "", modelData.code].filter(x => x).join("  ·  "); onClicked: Nav.open(modelData.id); Chip { visible: d.modelData.editable; icon: "edit"; text: "Change"; onClicked: Nav.edit = { mode: "edit", item: Store.byId[d.modelData.id] } } } }
        Note { visible: (root.r?.apps.length ?? 0) > 0; text: root.r?.desktop.length ? "Also set in these applications, which never get to see it:" : "Set in these applications:"; topPadding: 4 }
        Repeater { model: root.r?.apps ?? []; Row2 { required property var modelData; x: -8; width: parent.width + 16; height: 40; icon: Store.byId[modelData.id]?.icon ?? ""; title: modelData.name; onClicked: Nav.open(modelData.id); Tag { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.modelData.appName } } }
        Repeater { model: root.r?.errors.filter(e => !root.r.system.length || !e.includes("belongs")) ?? []; Note { required property string modelData; text: modelData } }
        Chip { visible: !!root.r?.ok && !root.r.desktop.length && !root.r.errors.length; icon: "add"; text: "Use it for a new shortcut"; onClicked: Nav.edit = { mode: "new", keys: [root.r.combo] } }
    }
    Card { Board { id: board; width: parent.width; pick: false; mods: []; lit: root.key; onChosen: (k, i) => { if (i) Nav.open(i.id); } } }
}
