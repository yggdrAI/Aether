import QtQuick
import Quickshell
import qs.services

// The frame of the two panels at the right edge: Notifications and Control Center.
// Arrow keys and Tab walk through everything in it, Escape goes back and then closes.
Overlay {
    id: root
    property string title
    property bool deep: false          // on an inner page
    property var tabs: [["center", "notifications", "Notifications"], ["control", "tune", "Controls"]]
    property bool drops: false         // opens downwards from the top right instead of sliding in
    property real wish: 10000          // height of the content
    property alias body: body
    property alias extra: extra.data   // buttons in the header
    property alias note: note.text
    default property alias content: page.data
    signal back()
    exclusiveKeys: false
    anchors { top: true; right: true; bottom: true }
    margins.top: 41
    implicitWidth: 448
    mask: Region { item: body }
    onOpenChanged: if (open) body.forceActiveFocus()
    function walk(on: bool): void {
        const from = body.Window.activeFocusItem ?? body; let n = from;
        for (let i = 0; i < 80; i++) { n = n.nextItemInFocusChain(on); if (!n || n === from) return; if (n !== body && n.visible && n.enabled) break; }
        n.forceActiveFocus(Qt.TabFocusReason);
    }

    Glass {
        id: body
        part: "center"
        focus: true
        Keys.onEscapePressed: { if (root.deep) { body.forceActiveFocus(); root.back(); } else Ui.close(); }
        Keys.onDownPressed: root.walk(true)
        Keys.onUpPressed: root.walk(false)
        Keys.onTabPressed: root.walk(true)
        Keys.onBacktabPressed: root.walk(false)
        width: 400; height: Math.min(root.height - 24, root.wish + 74 + (note.visible ? note.height + 4 : 0))
        x: 34 + (root.drops ? 0 : root.away * 420); y: 10
        opacity: Math.min(1, root.progress * 1.4)
        radius: 26
        transform: Scale { origin.x: body.width - 60; origin.y: -10; xScale: root.drops ? 1 - 0.08 * root.away : 1; yScale: xScale }
        Behavior on height { enabled: root.progress > 0.6; NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }

        Item {
            id: head
            x: 16; y: 14; width: parent.width - 32; height: 36
            BarButton { id: backButton; keys: true; visible: root.deep; anchors.verticalCenter: parent.verticalCenter; onClicked: root.back(); Icon { name: "arrow_back"; size: 19; height: 28 } }
            Label { x: root.deep ? 38 : 4; height: parent.height; text: root.title; font { pixelSize: 17; weight: Font.DemiBold } Behavior on x { NumberAnimation { duration: Theme.fast } } }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                Row { id: extra; spacing: 2; anchors.verticalCenter: parent.verticalCenter }
                Rectangle { // the other half of the same thing
                    width: 72; height: 30; radius: 15; color: Theme.surface; border { width: 1; color: Theme.border }
                    Repeater {
                        model: root.tabs
                        Rectangle {
                            id: tab
                            required property var modelData
                            required property int index
                            readonly property bool here: root.name === modelData[0]
                            x: 2 + index * 34; y: 2; width: 34; height: 26; radius: 13; color: here ? Theme.surfaceActive : tabMouse.containsMouse ? Theme.surfaceHover : "transparent"
                            activeFocusOnTab: !here
                            Keys.onSpacePressed: Ui.panel = modelData[0]
                            Keys.onReturnPressed: Ui.panel = modelData[0]
                            Ring {}
                            Icon { anchors.centerIn: parent; name: tab.modelData[1]; size: 16; fill: tab.here ? 1 : 0; color: tab.here ? Theme.text : Theme.textMuted }
                            Rectangle { visible: tab.index === 0 && !tab.here && Notifs.unread > 0; x: 21; y: 4; width: 7; height: 7; radius: 4; color: Theme.accent }
                            MouseArea { id: tabMouse; anchors.fill: parent; hoverEnabled: true; onClicked: if (!tab.here) { Ui.section = ""; Ui.panel = tab.modelData[0]; } }
                        }
                    }
                }
            }
        }
        Item { id: page; clip: true; anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: note.visible ? note.top : parent.bottom; topMargin: 8; bottomMargin: note.visible ? 4 : 12 } }
        Label { id: note; visible: text !== ""; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16; bottomMargin: 10 } height: visible ? implicitHeight + 6 : 0; wrapMode: Text.Wrap; maximumLineCount: 3; font.pixelSize: 11; color: Theme.red; textFormat: Text.PlainText }
    }
}
