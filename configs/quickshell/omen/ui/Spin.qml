import QtQuick
import qs.core
// Says that something here turns, so that the fast clock runs. Without any, only the graphs step along, slowly.
Item {
    id: root
    property bool on: true
    property bool counted: false
    function tell(): void { const y = on && visible; if (y !== counted) { counted = y; D.spin += y ? 1 : -1; } }
    onOnChanged: tell()
    onVisibleChanged: tell()
    Component.onCompleted: tell()
    Component.onDestruction: if (counted) D.spin--
}
