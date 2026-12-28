import QtQuick
import QtQuick.Effects
import qs.core
Item {
    id: root
    property var of: ({})
    property bool on: false
    signal chosen(bool add)
    signal opened()
    signal menu(real x, real y)
    readonly property bool hot: m.containsMouse || acts.containsMouse
    Rectangle { id: pic; width: parent.width; height: parent.height - 40; radius: 12; color: O.ink_(0.05); clip: false
        Item { id: inner; anchors.fill: parent; layer.enabled: true; layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 } Thumb { anchors.fill: parent; of: root.of; scale: root.hot ? 1.035 : 1; Behavior on scale { NumberAnimation { duration: O.ms(320); easing.type: Easing.OutCubic } } } }
        Rectangle { id: mask; anchors.fill: parent; radius: 12; visible: false; layer.enabled: true }
        Rectangle { anchors.fill: parent; radius: 12; color: "transparent"; border { width: root.on ? 2 : 1; color: root.on ? O.acc : O.ink_(root.hot ? 0.2 : 0.07) } }
        Rectangle { visible: !!root.of.duration; anchors { right: parent.right; bottom: parent.bottom; margins: 8 } width: du.implicitWidth + 12; height: 20; radius: 7; color: "#cc0a0c0f"; N { id: du; anchors.centerIn: parent; color: O.ink; text: O.secs(root.of.duration ?? 0) } }
        Rectangle { visible: root.of.kind === "gif" || !!root.of.parent && root.of.kind === "shot"; anchors { left: parent.left; bottom: parent.bottom; margins: 8 } width: kt.implicitWidth + 12; height: 20; radius: 7; color: "#cc0a0c0f"; N { id: kt; anchors.centerIn: parent; color: O.ink; text: root.of.kind === "gif" ? "GIF" : "Edited" } }
    }
    T { y: parent.height - 34; width: parent.width - 20; height: 17; text: O.base(root.of.path ?? ""); font.pixelSize: 12; color: root.of.gone ? O.faint : O.ink }
    N { y: parent.height - 17; width: parent.width; font.pixelSize: 10; color: O.faint; text: root.of.gone ? "File is gone" : [root.of.w ? root.of.w + " × " + root.of.h : "", O.bytes(root.of.size), O.when(root.of.created)].filter(x => x).join("  ") }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => { if (e.button === Qt.RightButton) root.menu(e.x, e.y); else root.chosen(!!(e.modifiers & Qt.ControlModifier)); } onDoubleClicked: root.opened() }
    MouseArea { id: acts; visible: root.hot || !!root.of.fav; hoverEnabled: true; x: parent.width - 36; y: 6; width: 30; height: 30; onClicked: S.go({ do: "edit", id: root.of.id, key: "fav", value: !root.of.fav }); Rectangle { anchors.fill: parent; radius: 15; color: "#b00a0c0f" } L { anchors.centerIn: parent; name: "star"; size: 15; full: !!root.of.fav; color: root.of.fav ? O.warm : O.ink } }
}
