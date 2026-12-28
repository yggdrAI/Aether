import QtQuick
import QtQuick.Window
// What a button does, after a moment
Loader {
    id: root
    property Item host
    property bool shown: false
    property string text: ""
    property string keys: ""
    property bool due: false
    onShownChanged: if (shown) wait.restart(); else { wait.stop(); due = false; }
    Timer { id: wait; interval: 420; onTriggered: root.due = true }
    active: due
    sourceComponent: Rectangle {
        parent: root.host.Window.contentItem; z: 4000; readonly property point at: root.host.mapToItem(parent, root.host.width / 2, root.host.height + 7); readonly property bool under: at.y + height < parent.height - 4
        x: Math.max(6, Math.min(parent.width - width - 6, at.x - width / 2)); y: under ? at.y : root.host.mapToItem(parent, 0, 0).y - height - 7; width: r.width + 20; height: 26; radius: 9; color: "#f61b1f25"; border { width: 1; color: O.ink_(0.1) }
        Row { id: r; x: 10; height: parent.height; spacing: 9; T { height: parent.height; text: root.text; font.pixelSize: 12 } N { visible: !!root.keys; height: parent.height; text: root.keys; color: O.faint } }
        opacity: 0; Component.onCompleted: opacity = 1; Behavior on opacity { NumberAnimation { duration: O.ms(110) } }
    }
}
