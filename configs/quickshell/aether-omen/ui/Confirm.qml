import QtQuick
import qs.core
// Asked before anything that ends, stops or loads something
Loader {
    active: D.question !== null; anchors.fill: parent; z: 900
    sourceComponent: Rectangle { id: r; color: "#a8020304"; readonly property var q: D.question; focus: true; Component.onCompleted: forceActiveFocus(); function yes(): void { const f = q.then; D.question = null; f(); }
        Keys.onEscapePressed: D.question = null
        Keys.onReturnPressed: if (!r.q.danger) r.yes()
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: D.question = null; onWheel: e => e.accepted = true }
        Rectangle { anchors.centerIn: parent; width: Math.min(460, r.width - 40); height: c.height + 44; radius: 24; color: "#14161a"; MouseArea { anchors.fill: parent }
            Column { id: c; x: 24; y: 22; width: parent.width - 48; spacing: 12; T { width: parent.width; text: r.q.title; font { family: O.display; pixelSize: 19; weight: Font.DemiBold } } P { text: r.q.text } Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: D.question = null } Btn { text: r.q.yes; strong: true; danger: !!r.q.danger; onClicked: r.yes() } } } } }
}
