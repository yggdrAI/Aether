import QtQuick
import qs.components
import qs.services
import qs.center
import qs.popup

Column {
    id: root
    property bool active: false
    property bool find: false // only when asked for
    onActiveChanged: if (!active) find = false
    spacing: 8
    Head {
        title: "Bluetooth"; switchable: Net.adapter !== null; on: Net.btOn
        detail: !Net.adapter ? "No adapter" : !Net.btOn ? "Off" : Net.btConnected.length ? Net.btConnected.map(d => d.name).join(", ") : "Nothing connected"
        onToggled: { root.find = false; Net.adapter.enabled = !Net.adapter.enabled; }
    }
    Rule {}
    BluetoothList { width: parent.width; active: root.active; find: root.find; line: true }
    Pick { visible: Net.btOn; icon: "search"; title: root.find ? "Looking for devices" : "Look for new devices"; word: root.find ? "Stop" : ""; on: root.find; onClicked: root.find = !root.find }
}
