import QtQuick
import qs.components
import qs.services

Column {
    id: root
    signal shoot(string kind)
    spacing: 6
    Heading { text: "Screenshot" }
    Grid {
        columns: 3; spacing: 8
        Repeater {
            model: [["shot-region", "Area", "crop_free"], ["shot-window", "Window", "select_window"], ["shot-full", "Screen", "fullscreen"]]
            Rectangle {
                id: b
                required property var modelData
                width: (root.width - 16) / 3; height: 70; radius: 16; color: bm.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: Theme.border }
                activeFocusOnTab: true; Keys.onReturnPressed: root.shoot(modelData[0]); Keys.onSpacePressed: root.shoot(modelData[0])
                Ring {}
                Column { anchors.centerIn: parent; spacing: 5; Icon { anchors.horizontalCenter: parent.horizontalCenter; name: b.modelData[2]; size: 21 } Label { anchors.horizontalCenter: parent.horizontalCenter; text: b.modelData[1]; font.pixelSize: 11 } }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: root.shoot(b.modelData[0]) }
            }
        }
    }
    Label { width: parent.width; leftPadding: 4; font.pixelSize: 11; color: Theme.textFaint; text: Recorder.capture ? "Saved and copied to the clipboard" : "Goes to the clipboard and opens in the editor" }
    Heading { text: "Record the screen" }
    Segments { width: parent.width; enabled: !Recorder.busy; options: [["none", "No sound"], ["system", "System"], ["mic", "Mic"], ["both", "Both"]]; value: Recorder.sound; onChosen: v => Recorder.setSound(v) }
    Rectangle {
        width: parent.width; height: 44; radius: 14; color: rm.containsMouse ? Theme.surfaceActive : Theme.surfaceHover; border { width: 1; color: Recorder.state === "on" ? Theme.red : Theme.border }
        activeFocusOnTab: true; Keys.onReturnPressed: rm.go(); Keys.onSpacePressed: rm.go()
        Ring {}
        Row {
            anchors.centerIn: parent; spacing: 8
            Icon { name: Recorder.state === "on" ? "stop_circle" : "radio_button_checked"; size: 18; height: 22; fill: 1; color: Theme.red }
            Label { height: 22; font.pixelSize: 12; text: ({ on: (Recorder.paused ? "Paused, stop  ·  " : "Stop  ·  ") + Recorder.time, asking: Recorder.capture ? "Starting…" : "Waiting for your choice…", saving: "Saving…" })[Recorder.state] ?? (Recorder.capture ? "Record this screen" : "Choose what to record") }
        }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: go(); function go(): void { if (Recorder.state === "on") Recorder.stop(); else if (!Recorder.busy) { Ui.close(); Recorder.start(); } } }
    }
    component Small: Rectangle {
        id: sm
        property string icon; property string name; property bool lit: false
        signal go()
        height: 40; radius: 14; color: sm2.containsMouse ? Theme.surfaceHover : Theme.surface; border { width: 1; color: lit ? Theme.accent : Theme.border }
        activeFocusOnTab: true; Keys.onReturnPressed: go(); Keys.onSpacePressed: go()
        Ring {}
        Row { anchors.centerIn: parent; spacing: 7; Icon { name: sm.icon; size: 17; height: 20 } Label { height: 20; font.pixelSize: 11; text: sm.name } }
        MouseArea { id: sm2; anchors.fill: parent; hoverEnabled: true; onClicked: sm.go() }
    }
    Row { visible: Recorder.capture; spacing: 8; topPadding: 2
        Small { width: (root.width - 16) / 3; icon: Recorder.state === "on" ? "pause" : "crop_free"; name: Recorder.state === "on" ? Recorder.paused ? "Resume" : "Pause" : "Record area"; onGo: if (Recorder.state === "on") Recorder.pause(); else { Ui.close(); Recorder.record("region"); } }
        Small { width: (root.width - 16) / 3; icon: "history"; lit: Recorder.replay !== null; name: Recorder.replay ? "Save replay" : "Replay is off"; onGo: if (Recorder.replay) Recorder.saveReplay(); else { Ui.close(); Recorder.open("record"); } }
        Small { width: (root.width - 16) / 3; icon: "photo_library"; name: "Library"; onGo: { Ui.close(); Recorder.open("library"); } }
    }
    Label { width: parent.width; leftPadding: 4; font.pixelSize: 11; color: Theme.textFaint; text: "Saved in Videos, Recordings" }
}
