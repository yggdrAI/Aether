import QtQuick
import Quickshell
import qs.components
import qs.services

// Rules for notifications: for all of them, or for one app
Column {
    id: root
    property string app: ""
    signal pick(string id)
    readonly property var rule: NotifConf.rule(app)
    // Apps seen in the history, and those with rules of their own
    readonly property var known: {
        const by = {}; for (const e of Notifs.history) by[e.id] = by[e.id] ?? { id: e.id, name: e.app, icon: e.icon };
        for (const id in NotifConf.apps) if (!by[id]) { const d = DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id); by[id] = { id, name: d?.name ?? id, icon: d?.icon ?? "" }; }
        return Object.values(by).sort((a, b) => a.name.localeCompare(b.name));
    }
    function about(id: string): string {
        const r = NotifConf.rule(id), l = []; if (r.block) return "Blocked";
        if (r.level === "high") l.push("Important"); if (r.level === "low") l.push("Quiet"); if (!r.popup && r.level !== "low") l.push("No pop-ups"); if (!r.sound) l.push("No sound"); if (r.through) l.push("Ignores Do Not Disturb");
        return l.join(", ");
    }
    spacing: 4
    component Choice: Item {
        property string title
        property string detail
        property alias on: sw.on
        signal toggled()
        width: root.width; height: detail ? 46 : 38; opacity: enabled ? 1 : 0.45
        Column { x: 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; spacing: 1
            Label { width: parent.width; text: title; font.pixelSize: 12 }
            Label { width: parent.width; visible: detail !== ""; text: detail; font.pixelSize: 11; color: Theme.textFaint } }
        Switch { id: sw; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } onToggled: parent.toggled() }
    }

    Column { // ---- all
        visible: root.app === ""; width: parent.width; spacing: 4
        Heading { text: "Do Not Disturb" }
        Choice { title: "Urgent notifications still pop up"; detail: "Low battery, heat and the like"; on: NotifConf.urgentThrough; onToggled: NotifConf.set("urgentThrough", !on) }
        Heading { text: "Sound" }
        Choice { title: "Play a sound"; on: NotifConf.sound; onToggled: NotifConf.set("sound", !on) }
        Slider { width: parent.width; enabled: NotifConf.sound; dimmed: !NotifConf.sound; icon: "volume_up"; value: NotifConf.volume; onMoved: v => { NotifConf.set("volume", v); try_.restart(); } Timer { id: try_; interval: 350; onTriggered: Notifs.ring(NotifConf.tone) } }
        Item { width: 1; height: 2 }
        Grid {
            columns: 3; spacing: 6; opacity: NotifConf.sound ? 1 : 0.45; enabled: NotifConf.sound
            Repeater { model: NotifConf.tones; PillButton { required property var modelData; width: (root.width - 12) / 3; primary: NotifConf.tone === modelData[0]; text: modelData[1]; onClicked: { NotifConf.set("tone", modelData[0]); Notifs.ring(modelData[0]); } } }
        }
        Heading { text: "Keep notifications" }
        Segments { width: parent.width; options: [["session", "Until restart"], ["day", "1 day"], ["week", "1 week"], ["month", "30 days"]]; value: NotifConf.keep; onChosen: v => NotifConf.set("keep", v) }
        Heading { text: "Pop-ups stay for" }
        Segments { width: parent.width; options: [[4, "4 s"], [6, "6 s"], [10, "10 s"], [20, "20 s"]]; value: Settings.toastSeconds; onChosen: v => { Settings.toastSeconds = v; Settings.save(); } }
        Heading { text: "Apps" }
        Label { visible: !root.known.length; text: "Apps appear here after their first notification"; font.pixelSize: 12; color: Theme.textFaint; height: 34; leftPadding: 4 }
        Repeater { model: ScriptModel { values: root.known; objectProp: "id" } Line { required property var modelData; app: modelData.icon || "dialog-information"; title: modelData.name; detail: root.about(modelData.id); onClicked: root.pick(modelData.id); end: Icon { name: "chevron_right"; size: 16; color: Theme.textFaint } } }
    }
    Column { // ---- one app
        visible: root.app !== ""; width: parent.width; spacing: 4
        Choice { title: "Allow notifications"; detail: root.rule.block ? "Nothing from this app is shown or kept" : ""; on: !root.rule.block; onToggled: NotifConf.setRule(root.app, "block", on) }
        Heading { text: "Importance" }
        Segments { width: parent.width; enabled: !root.rule.block; opacity: enabled ? 1 : 0.45; options: [["high", "Important", "priority_high"], ["normal", "Normal"], ["low", "Quiet", "volume_off"]]; value: root.rule.level; onChosen: v => NotifConf.setRule(root.app, "level", v) }
        Label { width: parent.width; leftPadding: 4; height: 24; font.pixelSize: 11; color: Theme.textFaint; text: ({ high: "Listed before the others", normal: "Listed by time", low: "No pop-up, no sound, not counted, listed last" })[root.rule.level] ?? "" }
        Choice { enabled: !root.rule.block && root.rule.level !== "low"; title: "Show pop-ups"; on: root.rule.popup && root.rule.level !== "low"; onToggled: NotifConf.setRule(root.app, "popup", !root.rule.popup) }
        Choice { enabled: !root.rule.block && root.rule.level !== "low"; title: "Play a sound"; on: root.rule.sound && root.rule.level !== "low"; onToggled: NotifConf.setRule(root.app, "sound", !root.rule.sound) }
        Choice { enabled: !root.rule.block && root.rule.level !== "low"; title: "Also during Do Not Disturb"; on: root.rule.through; onToggled: NotifConf.setRule(root.app, "through", !on) }
    }
}
