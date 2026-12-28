import QtQuick
import qs.components
import qs.core
import qs.ui
// The inspector: the selected thing itself, what is known about it, and what can be done with it
Item {
    id: root
    readonly property var it: N.item
    property var d: null                 // stays until the next answer is here, so nothing blinks
    readonly property bool fits: !!d && d.id === it?.id
    readonly property string status: fact("Status")
    readonly property string text: ["emoji", "sum"].includes(it?.kind) ? "" : d?.text ?? ""
    readonly property var facts: (d?.facts ?? []).filter(f => f[0] !== "Status" && f[1] !== it?.sub).slice(0, text ? 3 : 6)
    readonly property var near: (it?.kind === "emoji" ? [] : d?.actions ?? []).slice(1).filter(a => !grave(a.icon) && a.icon !== "bolt").slice(0, 2)
    readonly property bool can: !!it?.id
    function fact(k: string): string { return d?.facts?.find(f => f[0] === k)?.[1] ?? ""; }
    function grave(i: string): bool { return ["trash", "force", "delete", "close", "dangerous"].includes(i); }
    Connections { target: N; function onDetailChanged() { if (N.detail) { root.d = N.detail; if (!N.side) news.restart(); } } function onItemChanged() { if (!N.item?.id) root.d = null; else fresh.restart(); } }
    Component.onCompleted: d = N.detail

    Sheet { anchors.fill: parent; corner: C.rPlate; density: 0.032; rim: 0.62; sheen: 0.9 }
    Loader { id: hero; anchors.horizontalCenter: parent.horizontalCenter; y: 2; width: parent.width - 4; height: N.side ? 128 : root.text ? 164 : Math.min(270, root.height - 250); Behavior on height { Ease { duration: C.slow } } sourceComponent: N.conf.look?.stage === "hologram" ? beam : solid }
    Component { id: solid; Solid { it: root.it; busy: N.busy } }
    Component { id: beam; Holo { it: root.it; busy: N.busy } }

    Column { id: name; x: C.s4; width: parent.width - C.s4 * 2; y: hero.height + 4; spacing: 3; transform: Translate { id: lift }
        ParallelAnimation { id: fresh; Ease { target: name; property: "opacity"; from: 0.2; to: 1; duration: C.slow } Ease { target: lift; property: "y"; from: 6; to: 0; duration: C.slow } }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.it?.id ? (root.it.title ?? "").replace(/\s*\n\s*/g, " ") : ""; font { family: C.display; pixelSize: C.title; weight: Font.DemiBold; letterSpacing: -0.2 } }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; visible: !!text && !N.side; text: (root.it?.id ? root.it.sub ?? "" : "").replace(/\s*\n\s*/g, " "); color: C.faint; font.pixelSize: C.small }
        Item { visible: !!root.status && !N.side; width: parent.width; height: 28
            Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } spacing: 7; readonly property bool runs: root.status.startsWith("Running")
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: parent.runs ? C.ice : "transparent"; border { width: parent.runs ? 0 : 1; color: C.faint } }
                T { height: 18; text: root.status; color: parent.runs ? C.ice : C.faint; font.pixelSize: C.small } } } }

    // Known
    Flow { id: known; x: C.s4; width: parent.width - C.s4 * 2; y: name.y + name.height + 18; spacing: 0; opacity: N.side || !root.it?.id ? 0 : 1; visible: opacity > 0; Behavior on opacity { Ease { duration: C.quick } } transform: Translate { id: lift2 }
        Ease { id: news; target: lift2; property: "y"; from: root.fits ? 5 : 0; to: 0; duration: C.slow }
        Repeater { model: root.facts; Item { id: fa; required property var modelData; readonly property bool brief: modelData[1].length < 18; width: brief ? known.width / 2 : known.width; height: 18 + fv.height + 12
            T { width: parent.width; height: 16; text: fa.modelData[0]; color: C.faint; font.pixelSize: C.tiny }
            T { id: fv; y: 17; width: parent.width - 8; text: fa.modelData[1] === "once" ? "Once" : fa.modelData[1]; color: C.ink_(0.9); wrapMode: fa.brief ? Text.NoWrap : Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 2; font { family: fa.modelData[0] === "Identifier" || fa.modelData[0] === "Command" ? C.aether : C.font; pixelSize: C.body } }
            // How often, against the application you open most
            Rectangle { visible: fa.modelData[0] === "Opened" && root.d?.use > 0; y: 24; x: fv.implicitWidth + 10; width: Math.max(20, parent.width - x - 14); height: 3; radius: 2; color: C.ink_(0.09); Rectangle { height: 3; radius: 2; color: C.ice; width: Math.max(3, parent.width * (root.d?.use ?? 0)); Behavior on width { Ease { duration: C.slow } } } } } } }
    Item { visible: !!root.text && known.visible; opacity: known.opacity; x: C.s3; width: parent.width - C.s3 * 2; y: known.y + known.height + 2; height: Math.max(0, Math.min(prose.implicitHeight + 18, acts.y - y - C.s3)); clip: true
        Rectangle { anchors.fill: parent; radius: C.rRow; color: Qt.rgba(0, 0, 0, 0.22) }
        T { id: prose; x: C.s3; y: 9; width: parent.width - C.s3 * 2; height: parent.height - 16; verticalAlignment: Text.AlignTop; text: root.text; color: C.ink_(0.7); font { family: C.aether; pixelSize: C.tiny } lineHeight: 1.22; wrapMode: Text.WrapAnywhere } }

    // The likely things to do; the rest behind the dots
    Row { id: acts; x: C.s3; y: parent.height - 34 - C.s3; spacing: 6; opacity: root.can && !N.side ? 1 : 0; visible: opacity > 0; Behavior on opacity { Ease { duration: C.quick } }
        readonly property real wide: root.width - C.s3 * 2
        Knob { width: acts.wide - (root.near.length + (more.visible ? 1 : 0)) * 40; text: root.fits && !["ai", "web", "sum", "emoji"].includes(root.it.kind) ? root.d.actions?.[0]?.label ?? N.verb(root.it) : N.verb(root.it); danger: root.fits && root.grave(root.d.actions?.[0]?.icon); onUsed: N.run("") }
        Repeater { model: root.near; Knob { required property var modelData; icon: modelData.icon; tip: modelData.label; onUsed: N.run(modelData.id) } }
        Knob { id: more; visible: (root.d?.actions?.length ?? 0) > 1 && root.it?.kind !== "emoji"; icon: "more_horiz"; tip: "All actions"; onUsed: N.details() } }

    // Everything that can be done
    Scroll { x: C.s2; width: parent.width - C.s2 * 2; y: name.y + name.height + C.s3; height: root.height - y - C.s2; contentHeight: ac.height; visible: opacity > 0; opacity: N.side && root.fits ? 1 : 0; Behavior on opacity { Ease {} }
        onVisibleChanged: contentY = 0
        Connections { target: N; function onActChanged() { ac.parent.parent.keep(N.act * 36); } }
        function keep(y: real): void { if (y < contentY) contentY = y; else if (y + 36 > contentY + height) contentY = y + 36 - height; }
        Column { id: ac; width: parent.width
            Repeater { model: root.d?.actions ?? []; Item { id: a; required property var modelData; required property int index; readonly property bool on: index === N.act; width: ac.width; height: 36
                readonly property color hue: root.grave(modelData.icon) ? C.warm : on ? C.ink : C.dim
                Icon { x: C.s3; width: 20; height: 36; name: a.modelData.icon; size: 18; color: a.hue } T { x: 42; width: parent.width - 50; height: 36; text: a.modelData.label; color: a.hue }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: m => { if (N.moved(mapToItem(null, m.x, m.y))) N.act = a.index; }; onClicked: N.run(a.modelData.id) } } } }
        Glide { parent: ac.parent; z: -1; width: ac.width; height: 36; y: N.act * 36; Behavior on y { enabled: N.side; Ease {} } } }
}
