import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var checks: null
    readonly property int bad: (checks ?? []).filter(c => c.state === "bad").length
    readonly property int warn: (checks ?? []).filter(c => c.state === "warn").length
    function load(): void { checks = null; Api.call("health", null, r => checks = r, e => Nav.say(e, true)); }
    Component.onCompleted: load()
    Connections { target: Api; function onChanged(what) { if (what !== "discover") root.load(); } }
    Item { width: parent.width; height: 40
        Row { spacing: 12; Icon { height: 40; size: 28; name: !root.checks ? "progress_activity" : root.bad ? "error" : root.warn ? "warning" : "verified"; color: root.bad ? Theme.red : Theme.accent } Label { height: 40; font { family: "Inter Display"; pixelSize: 19; weight: Font.DemiBold } text: !root.checks ? "Checking" : root.bad ? `${root.bad} problem${root.bad > 1 ? "s" : ""} to fix` : root.warn ? `Nothing broken, ${root.warn} thing${root.warn > 1 ? "s" : ""} to look at` : "Everything is in order" } }
        Chip { anchors.right: parent.right; implicitHeight: 34; icon: "refresh"; text: "Check again"; onClicked: root.load() } }
    Card { visible: !!root.checks; spacing: 4; Repeater { model: root.checks ?? []; Check { required property var modelData; c: modelData; onFix: { if (c.key === "launchers") Api.act("health.launchers", null, l => Nav.say(`${l.length} hidden. Show them again on the Launcher page.`)); else Api.plan("plan.fix", { key: c.key }); } } } }
    Note { text: "Checking only reads. Every fix first shows what it would change. For one application, open it and choose Troubleshoot."; color: Theme.textFaint }
}
