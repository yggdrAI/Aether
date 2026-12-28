import QtQuick
import qs.core
// Asked before anything that takes something away or runs something
Loader {
    active: S.question !== null; anchors.fill: parent; z: 6000
    sourceComponent: Rectangle { id: r; color: "#a8020304"; readonly property var q: S.question; focus: true; Component.onCompleted: { forceActiveFocus(); opacity = 1; } opacity: 0; Behavior on opacity { NumberAnimation { duration: O.ms(130) } } function yes(): void { const f = q.then; S.question = null; f(true); } function other(): void { const f = q.then; S.question = null; f(false); }
        Keys.onEscapePressed: S.question = null
        Keys.onReturnPressed: if (!r.q.danger) r.yes()
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: S.question = null; onWheel: e => e.accepted = true }
        Rectangle { anchors.centerIn: parent; width: Math.min(460, r.width - 40); height: c.height + 44; radius: 22; color: "#15181c"; border { width: 1; color: O.ink_(0.09) } MouseArea { anchors.fill: parent }
            Column { id: c; x: 24; y: 22; width: parent.width - 48; spacing: 12; T { width: parent.width; text: r.q.title; font { family: O.display; pixelSize: 18; weight: Font.DemiBold } } P { text: r.q.text } N { visible: !!r.q.code; width: parent.width; text: r.q.code ?? ""; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone; color: O.ink } Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: S.question = null } Btn { visible: !!r.q.no; text: r.q.no ?? ""; onClicked: r.other() } Btn { text: r.q.yes; strong: true; danger: !!r.q.danger; onClicked: r.yes() } } } } }
}
