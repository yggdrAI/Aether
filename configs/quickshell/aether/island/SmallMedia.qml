import QtQuick
import qs.services

// Something plays: cover and movement. Its name was there a moment ago, comes back under the pointer, and is in the status bar.
Item {
    property var d: null
    property bool shown: true
    implicitWidth: 104; implicitHeight: 30
    Cover { x: 5; width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter }
    Bars { seen: parent.shown; tall: 13; anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter } }
}
