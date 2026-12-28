import QtQuick
import qs.components
import qs.services

Column {
    id: root
    spacing: 4
    Repeater {
        model: Theme.modes
        Line {
            required property var modelData
            icon: modelData[2]; title: modelData[1]; on: Theme.mode === modelData[0]; onClicked: Theme.setMode(modelData[0])
            detail: ({ dynamic: "Colours and light follow the wallpaper", dark: "Always dark", light: "Always light", aether: "Without any colour", custom: "Your own colour" })[modelData[0]] ?? ""
        }
    }
    Item { width: 1; height: 4 }
    PillButton { text: "Motion settings…"; onClicked: { Ui.close(); Panels.motion(); } }
    PillButton { text: "All glass settings…"; onClicked: { Ui.close(); Panels.glass(); } }
}
