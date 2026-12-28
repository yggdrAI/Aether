import QtQuick
import qs.components
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property string tip: ""
    property string keys: ""
    property bool strong: false
    property bool danger: false
    property bool on: false
    property bool bare: false
    property int tall: 32
    signal clicked()
    readonly property color tone: danger ? O.hot : O.ink
    implicitWidth: text ? r.width + 26 : tall; implicitHeight: tall; radius: tall / 2; opacity: enabled ? 1 : 0.36; activeFocusOnTab: true
    color: strong ? Qt.alpha(tone, m.containsMouse ? 1 : 0.9) : on ? O.ink_(0.9) : danger ? Qt.alpha(O.hot, m.containsMouse ? 0.24 : 0.12) : O.ink_(m.containsMouse ? 0.14 : bare ? 0 : 0.07); Behavior on color { ColorAnimation { duration: O.ms(130) } }
    scale: m.pressed ? 0.965 : 1; Behavior on scale { NumberAnimation { duration: O.ms(110); easing.type: Easing.OutCubic } }
    border { width: activeFocus ? 1.5 : 0; color: O.acc }
    readonly property color front: strong ? (danger ? "#ffffff" : O.black) : danger ? "#ff9388" : on ? O.black : O.ink
    Row { id: r; anchors.centerIn: parent; spacing: 7; L { visible: !!root.icon; name: root.icon === "circle-stop" ? "square" : root.icon; size: root.icon === "circle-stop" ? 13 : 16; height: 18; color: root.front; full: ["play", "circle-stop"].includes(root.icon) } T { visible: !!root.text; height: 18; text: root.text; color: root.front; font { pixelSize: 12; weight: Font.DemiBold } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
    Keys.onReturnPressed: root.clicked(); Keys.onSpacePressed: root.clicked()
    Tip { host: root; shown: m.containsMouse && !m.pressed && !!root.tip; text: root.tip; keys: root.keys }
}
