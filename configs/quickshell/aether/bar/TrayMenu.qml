import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services

// Menu of a tray icon. The entries come from the app; submenus open in place.
Overlay {
    id: root
    name: "menu"
    screen: Ui.flyoutScreen ?? Quickshell.screens[0]
    exclusiveKeys: false
    enter: 230; leave: 160
    anchors { top: true; right: true }
    margins.top: 45
    implicitWidth: 340; implicitHeight: Math.min(760, (screen?.height ?? 1080) - 80)
    mask: Region { item: card }
    property var item: null
    property var trail: [] // opened submenus
    onOpenChanged: if (open) card.forceActiveFocus()
    function take(): void { if (Ui.panel === "menu" && Ui.trayItem) { item = Ui.trayItem; trail = []; } }
    Connections { target: Ui; function onTrayItemChanged() { root.take(); } function onPanelChanged() { root.take(); } }
    Component.onCompleted: take()
    QsMenuOpener { id: opener; menu: root.trail.length ? root.trail[root.trail.length - 1] : root.item?.menu ?? null }

    component Entry: Rectangle {
        id: line
        property string label
        property string icon
        property string symbol
        property bool more: false
        property bool live: true
        signal chosen()
        width: 248; height: 32; radius: 12; color: mouse.containsMouse && live ? Theme.surfaceHover : "transparent"
        Icon { x: 9; height: 32; name: line.symbol; size: 16; color: Theme.textMuted; visible: line.symbol !== "" }
        IconImage { x: 9; anchors.verticalCenter: parent.verticalCenter; implicitSize: 16; source: line.icon; visible: line.icon !== "" && line.symbol === "" }
        Label { x: line.icon || line.symbol ? 34 : 12; width: parent.width - x - 26; height: 32; text: line.label; textFormat: Text.PlainText; font.pixelSize: 12; color: line.live ? Theme.text : Theme.textFaint }
        Icon { anchors { right: parent.right; rightMargin: 8 } height: 32; name: "chevron_right"; size: 16; color: Theme.textMuted; visible: line.more }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: line.live; onClicked: line.chosen() }
    }
    Glass {
        id: card
        part: "menus"
        focus: true; clipContent: true
        Keys.onEscapePressed: Ui.close()
        readonly property real iconX: root.width - ((root.screen?.width ?? 1920) - Ui.flyoutX)
        x: Math.max(0, Math.min(root.width - width - 14, iconX - width / 2)); y: 6
        width: 260; height: Math.min(root.height - 46, list.implicitHeight + 12)
        radius: 18; depth: 0.5; opacity: root.progress
        transform: Scale { origin.x: Math.max(0, Math.min(parent?.width ?? 0, 150)); origin.y: -10; xScale: 1 - 0.07 * root.away; yScale: xScale }
        Flickable {
            anchors { fill: parent; margins: 6 }
            contentHeight: list.implicitHeight; boundsBehavior: Flickable.StopAtBounds; clip: true
            Column {
                id: list
                Entry { visible: root.trail.length > 0; symbol: "chevron_left"; label: "Back"; onChosen: root.trail = root.trail.slice(0, -1) }
                Repeater {
                    model: opener.children
                    Loader {
                        id: slot
                        required property var modelData
                        sourceComponent: modelData.isSeparator ? divider : entry
                        Component { id: divider; Item { width: 248; height: 9; Rectangle { x: 10; y: 4; width: 228; height: 1; color: Theme.ink(0.1) } } }
                        Component {
                            id: entry
                            Entry {
                                label: slot.modelData.text.replace(/_(?!_)/, "").replace(/&(?!&)/, ""); icon: slot.modelData.icon; live: slot.modelData.enabled; more: slot.modelData.hasChildren
                                symbol: slot.modelData.buttonType === QsMenuButtonType.None ? "" : slot.modelData.buttonType === QsMenuButtonType.RadioButton ? (slot.modelData.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked") : slot.modelData.checkState === Qt.Checked ? "check_box" : "check_box_outline_blank"
                                onChosen: { if (more) root.trail = [...root.trail, slot.modelData]; else { slot.modelData.triggered(); Ui.close(); } }
                            }
                        }
                    }
                }
            }
        }
    }
}
