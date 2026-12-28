import QtQuick
import qs.components
import qs.core
import qs.ui

Page {
    id: root
    property var o: null
    function load(): void { Api.call("overview", null, r => o = r); }
    Component.onCompleted: load()
    Connections { target: Api; function onChanged() { root.load(); } }
    component Stat: Card {
        property string value
        property string name
        property string note
        property string go
        width: (parent.width - 36) / 4; spacing: 3
        Label { width: parent.width; height: 36; text: value; font { family: "Inter Display"; pixelSize: 28; weight: Font.DemiBold; features: ({}) } }
        Label { width: parent.width; text: name; color: Theme.textMuted; font.pixelSize: 12 }
        Label { width: parent.width; text: note; color: Theme.textFaint; font.pixelSize: 11 }
        TapHandler { onTapped: if (parent.go) Nav.go(parent.go) }
    }
    Row {
        width: parent.width; spacing: 12
        Stat { value: root.o?.apps ?? "–"; name: "Applications"; note: root.o ? Object.entries(root.o.sources).map(s => `${s[1]} ${Api.sources[s[0]]}`).join(", ") : ""; go: "apps" }
        Stat { value: root.o?.packages.toLocaleString(Qt.locale(), "f", 0) ?? "–"; name: "Packages"; note: root.o ? `${root.o.explicit} installed by you` : ""; go: "packages" }
        Stat { value: Store.updates.time ? Store.updateCount : "–"; name: Store.updateCount === 1 ? "Update" : "Updates"; note: Store.checking ? "Checking…" : Store.updates.time ? "Checked " + Api.when(Store.updates.time).toLowerCase() : "Not checked yet"; go: "updates" }
        Stat { value: root.o ? Api.size(root.o.size) : "–"; name: "Installed software"; note: root.o ? `${Api.size(root.o.appSize)} of it applications` : ""; go: "storage" }
    }
    Flow {
        width: parent.width; spacing: 6
        Chip { implicitHeight: 32; icon: "add"; text: "Install an app"; onClicked: Nav.go("discover") }
        Chip { implicitHeight: 32; icon: "delete"; text: "Uninstall an app"; onClicked: Nav.go("apps") }
        Chip { implicitHeight: 32; icon: "refresh"; text: Store.checking ? "Checking…" : "Check for updates"; onClicked: Store.check() }
        Chip { implicitHeight: 32; icon: "deployed_code_update"; text: "Update everything"; visible: Store.updates.repo.length > 0; onClicked: Api.plan("plan.upgrade") }
        Chip { implicitHeight: 32; icon: "cleaning_services"; text: "Clean package cache"; onClicked: Api.plan("plan.cache", { mode: "old" }) }
        Chip { implicitHeight: 32; icon: "dns"; text: "Repositories"; onClicked: Nav.go("settings") }
    }
    Card {
        visible: (root.o?.attention.length ?? 0) > 0; spacing: 2
        Head { text: "Needs attention" }
        Repeater { model: root.o?.attention ?? []; Row2 { required property var modelData; x: -8; width: parent.width + 16; symbol: modelData.icon; title: modelData.text; onClicked: Nav.go(modelData.go); Icon { name: "chevron_right"; height: 28; color: Theme.textFaint } } }
    }
    Row {
        width: parent.width; spacing: 12
        Card {
            id: act
            width: (parent.width - 12) / 2; height: 244
            property int hot: -1
            readonly property var days: root.o?.days ?? []
            readonly property real most: Math.max(1, ...days.map(d => d.installed + d.upgraded + d.removed))
            Item { width: parent.width; height: 24
                Head { text: "Package activity" }
                Label { anchors.right: parent.right; height: 24; color: Theme.textMuted; font.pixelSize: 11
                    text: { const d = act.days[act.hot]; return d ? `${Qt.formatDate(new Date(d.day + "T12:00"), "d MMM")}:  ${d.installed} installed, ${d.upgraded} updated, ${d.removed} removed` : "Changes per day, two weeks"; } } }
            Item {
                id: plot
                width: parent.width; height: 176
                readonly property real scale: Math.log(act.most + 1)
                Rectangle { y: 150; width: parent.width; height: 1; color: Theme.border }
                Repeater {
                    model: act.days
                    Item {
                        id: day
                        required property var modelData
                        required property int index
                        readonly property int n: modelData.installed + modelData.upgraded + modelData.removed
                        x: index * plot.width / 14; width: plot.width / 14; height: 176
                        Rectangle { readonly property real tall: day.n ? Math.max(4, 122 * Math.log(day.n + 1) / plot.scale) : 0; x: 5; width: parent.width - 10; y: 150 - tall; height: tall; topLeftRadius: 4; topRightRadius: 4; color: Theme.accent; opacity: act.hot === day.index || act.hot < 0 ? 0.85 : 0.4; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 154; height: 20; font.pixelSize: 10; color: Theme.textFaint; text: day.index % 3 === 1 ? Qt.formatDate(new Date(day.modelData.day + "T12:00"), "d MMM") : "" }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 150 - (day.n ? Math.max(4, 122 * Math.log(day.n + 1) / plot.scale) : 0) - 18; font.pixelSize: 10; color: Theme.textMuted; visible: day.n > 0 && (act.hot === day.index || day.n === act.most); text: day.n }
                        HoverHandler { onHoveredChanged: act.hot = hovered ? day.index : act.hot === day.index ? -1 : act.hot }
                    }
                }
            }
        }
        Card {
            width: (parent.width - 12) / 2; height: 244; spacing: 4
            Head { text: "Largest applications" }
            Bars { width: parent.width; icons: true; clickable: true; rows: (root.o?.largest ?? []).slice(0, 5); onPicked: r => Nav.open(r.id, "storage") }
        }
    }
    Row {
        width: parent.width; spacing: 12
        component Recent: Card {
            id: recent
            property string name
            property var list: []
            property string key
            property string none
            width: (parent.width - 24) / 3; spacing: 2; height: 44 + Math.max(1, Math.min(6, list.length)) * 42 + 28
            Head { text: recent.name }
            Note { visible: !recent.list.length; text: recent.none; color: Theme.textFaint }
            Repeater { model: recent.list.slice(0, 6); Row2 { required property var modelData; x: -8; width: parent.width + 16; icon: modelData.icon || "application-x-executable"; title: modelData.name; onClicked: Nav.open(modelData.id, ""); Label { height: 28; text: Api.when(modelData[recent.key]); color: Theme.textFaint; font.pixelSize: 11 } } }
        }
        Recent { name: "Recently installed"; key: "installed"; list: root.o?.installed ?? [] }
        Recent { name: "Recently updated"; key: "updated"; list: root.o?.updated ?? [] }
        Recent { name: "Recently used"; key: "used"; list: root.o?.used ?? []; none: "Apps you start from the dock or launcher show up here" }
    }
}
