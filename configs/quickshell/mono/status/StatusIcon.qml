import QtQuick
import qs.components
import qs.services

// One place in the status bar: an icon, optionally with text or a dot. Every icon has the same size, stroke and slot.
Item {
    id: root
    property string icon: ""         // see Solid.qml
    property string ghost: ""        // faint full scale behind it
    property Component glyph: null   // drawn icon used instead
    property string text: ""
    property string widest: ""       // text to reserve room for, so that the others stay where they are
    property int textSize: 12
    property bool textFirst: false   // text at the left of the icon
    property color ink: Theme.wallInk
    property color tint: ink
    property color dot: "transparent"
    property color active: Theme.accent // while its menu is open
    property string tip: ""
    property string flyout: ""       // menu this icon owns
    property bool toggles: false     // a click does something itself; the menu opens with the right button
    readonly property bool open: flyout !== "" && Ui.panel === "flyout" && Ui.flyout === flyout
    property bool lit: open
    readonly property bool hovered: mouse.containsMouse
    readonly property color shade: lit ? active : hovered && tint.hslSaturation < 0.2 ? ink : tint // a warning keeps its colour
    readonly property bool tipWanted: mouse.containsMouse && Ui.panel === "" // never over an open menu
    onTipWantedChanged: tipWanted ? Tips.show(root, tip) : Tips.hide(root)
    signal clicked()
    signal secondary()
    signal middle()
    signal scrolled(int steps)

    function toggleFlyout(kind: string): void { Tips.hide(root); Ui.toggleFlyout(kind, centre()); }
    function centre(): real { return root.mapToItem(null, root.width / 2, 0).x + 12; } // 12: the bar's left margin

    implicitWidth: Math.max(32, row.implicitWidth + 14); implicitHeight: 32
    onTipChanged: if (tipWanted) Tips.show(root, tip)
    Component.onDestruction: Tips.hide(root)

    Rectangle {
        anchors { fill: parent; topMargin: 3; bottomMargin: 3; leftMargin: 1; rightMargin: 1 }
        radius: 8; color: Qt.alpha(root.ink, mouse.pressed ? 0.17 : root.lit ? 0.12 : root.hovered ? 0.09 : 0)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5; layoutDirection: root.textFirst ? Qt.RightToLeft : Qt.LeftToRight
        Loader {
            id: drawn
            active: root.glyph !== null || root.icon !== ""; visible: active; anchors.verticalCenter: parent.verticalCenter
            sourceComponent: root.glyph ?? plain
            Binding { target: drawn.item; property: "color"; value: root.shade; when: drawn.item !== null && drawn.item.color !== undefined }
            Component { id: plain; Solid { size: 18; name: root.icon; ghost: root.ghost; soft: true; Behavior on color { ColorAnimation { duration: Theme.fast } } } }
        }
        Label {
            visible: root.text !== ""; height: 32; width: Math.max(implicitWidth, room.advanceWidth); horizontalAlignment: Text.AlignRight
            text: root.text; color: root.shade; font { pixelSize: root.textSize; weight: Font.DemiBold }
            TextMetrics { id: room; text: root.widest; font { family: Theme.font; pixelSize: root.textSize; weight: Font.DemiBold; features: ({ "tnum": 1 }) } }
            Behavior on color { ColorAnimation { duration: Theme.fast } }
        }
    }
    Rectangle { // something is new, or in use
        x: row.x + 13; y: 6; width: 6; height: 6; radius: 3; color: root.dot
        scale: root.dot.a > 0 ? 1 : 0
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: mouse
        property real wheel: 0
        anchors.fill: parent; hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: e => {
            const menu = root.flyout !== "" && e.button === (root.toggles ? Qt.RightButton : Qt.LeftButton);
            if (menu) root.toggleFlyout(root.flyout);
            else if (e.button === Qt.LeftButton) root.clicked();
            else if (e.button === Qt.MiddleButton) root.middle();
            else root.secondary();
        }
        onWheel: e => { wheel += e.angleDelta.y; const n = Math.trunc(wheel / 120); if (n) { wheel -= n * 120; root.scrolled(n); } }
    }
}
