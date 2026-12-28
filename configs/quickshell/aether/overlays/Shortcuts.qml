import QtQuick
import qs.components
import qs.services

// Super+/ cheat sheet. Keep in step with ~/.config/hypr/config/aether.lua and binds.lua.
Overlay {
    id: root
    name: "keys"
    onOpenChanged: if (open) body.forceActiveFocus()
    implicitWidth: 1060; implicitHeight: 750
    readonly property var groups: [
        ["Open", [["Super", "Applications", true], ["Enter", "Terminal"], ["I", "Application manager"], ["K", "Shortcut manager"], ["E", "Files"], ["W", "Firefox"], ["T", "Text editor"], ["C", "Calculator"], [".", "Emoji"], ["Ctrl Shift Esc", "System monitor", true]]],
        ["Desktop", [["A", "Control centre"], ["V", "Clipboard history"], ["Shift W", "Wallpapers"], ["Ctrl W", "Random wallpaper"], ["L", "Lock"], ["Alt C", "Power menu"], ["/", "This list"], ["Shift Esc", "Switch to Noctalia"]]],
        ["Windows", [["Tab", "Switch window"], ["Q", "Close"], ["F", "Fullscreen"], ["F11", "Immersive"], ["D", "Maximise"], ["M", "Minimise"], ["Alt Space", "Float"], ["Arrows", "Move focus"], ["Shift Arrows", "Move window"], ["Drag", "Move or resize"]]],
        ["Layouts", [["Z", "Choose a layout"], ["Alt Arrows", "Snap to a side or corner"], ["Alt Z", "Undo the last layout"], ["Alt D", "Free all windows"], ["Alt T", "Tile all windows"]]],
        ["Workspaces", [["1 – 9", "Go to workspace"], ["Shift 1 – 9", "Send window there"], ["Ctrl ← →", "Previous or next"], ["S", "Scratchpad"], ["Shift S", "Send to scratchpad"]]],
        ["Capture", [["Print", "Screenshot a region", true], ["Print", "Whole screen"], ["P", "Pick a colour"]]],
        ["Touchpad", [["4 fingers ↑ ↓", "Volume", true], ["4 fingers ← →", "Switch workspace", true], ["3 fingers ↓", "Minimise all", true], ["3 fingers ↑", "Restore or last window", true], ["3 fingers ←", "Float window", true]]]]
    component Key: Rectangle {
        property string text
        width: Math.max(22, cap.implicitWidth + 12); height: 22; radius: 6
        color: Theme.surfaceHover; border { width: 1; color: Theme.borderBright }
        Label { id: cap; anchors.centerIn: parent; text: parent.text; font.pixelSize: 11 }
    }
    component Group: Column {
        id: g
        required property var info
        width: 300; spacing: 7
        Label { text: g.info[0]; font { pixelSize: 13; weight: Font.DemiBold } height: 24 }
        Repeater {
            model: g.info[1]
            Item {
                id: line
                required property var modelData
                width: 300; height: 24
                Row {
                    spacing: 4; anchors.verticalCenter: parent.verticalCenter
                    Key { text: "Super"; visible: !line.modelData[2] }
                    Repeater { model: /–|← →/.test(line.modelData[0]) ? line.modelData[0].replace(/^(Shift|Ctrl) /, "$1|").split("|") : line.modelData[0].split(" "); Key { required property string modelData; text: modelData } }
                }
                Label { x: 164; width: 136; height: 24; text: line.modelData[1]; color: Theme.textMuted; font.pixelSize: 12 }
            }
        }
    }
    Glass {
        part: "dialogs"
        id: body
        focus: true
        Keys.onEscapePressed: Ui.close()
        anchors.centerIn: parent; width: 980; height: 662
        scale: 1 - 0.04 * root.away; opacity: root.progress
        radius: 26
        Row {
            x: 28; y: 24; spacing: 14
            Column { spacing: 22; Group { info: root.groups[0] } Group { info: root.groups[3] } }
            Column { spacing: 22; Group { info: root.groups[1] } Group { info: root.groups[6] } Group { info: root.groups[5] } }
            Column { spacing: 14; Group { info: root.groups[2] } Group { info: root.groups[4] } }
        }
    }
}
