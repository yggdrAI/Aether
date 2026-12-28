import QtQuick
import qs.components
import qs.services

// A recording or a download that goes on
Item {
    id: root
    property var d: null
    property bool shown: true
    readonly property bool rec: d?.kind === "recording"
    readonly property int count: Object.keys(Island.loading).length
    implicitWidth: row.width + 26; implicitHeight: 30
    Row {
        id: row
        x: 13; height: parent.height; spacing: 8
        Rectangle { visible: root.rec; width: 9; height: 9; radius: 5; color: Recorder.paused ? Tint.amber : Tint.red; anchors.verticalCenter: parent.verticalCenter }
        Glyph { visible: !root.rec; name: "download"; size: 14; anchors.verticalCenter: parent.verticalCenter }
        Words { height: parent.height; font.pixelSize: 12; text: root.rec ? Recorder.state === "saving" ? "Saving" : Recorder.time : root.count > 1 ? root.count + " downloads" : "Downloading" }
    }
}
