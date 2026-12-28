import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    leftMargin: 28; rightMargin: 18; topMargin: 14
    property string mode: "region"
    property var chosen: []
    readonly property var modes: [["region", "crop", "Area", "Drag an area or click a window. Arrows move it, Shift and arrows resize it"], ["window", "app-window", "Active window", "The window in front of this one, also where others cover it"], ["full", "monitor", "This screen", "The screen you are working on"], ["all", "layout-grid", "All screens", "Every connected screen in one picture"], ["last", "repeat", "Last area", "The same place as the last time"]]
    function shoot(): void { const later = ["full", "all", "window"].includes(mode) ? Math.max(1, S.conf.delay ?? 0) : S.conf.delay ?? 0; S.go(chosen.length && mode === "all" ? { do: "shot", mode: "screens", outputs: chosen, delay: later } : { do: "shot", mode, delay: later }); }
    Head { title: "Capture"; sub: "Saved in " + S.shotDir
        Btn { icon: "pipette"; text: "Pick a colour"; onClicked: S.go({ do: "color" }) } Btn { icon: "scan-text"; text: "Read text or code"; onClicked: S.go({ do: "text" }) } }
    Flow { width: parent.width; spacing: 12
        Repeater { model: root.modes; Rectangle { id: c; required property var modelData; readonly property bool on: root.mode === modelData[0]; width: root.part(5); height: 96; radius: 16; color: on ? O.acc_(0.13) : O.ink_(cm.containsMouse ? 0.08 : 0.04); border { width: 1; color: on ? O.acc_(0.6) : O.ink_(0.06) } Behavior on color { ColorAnimation { duration: O.ms(140) } } L { x: 16; y: 18; name: c.modelData[1]; size: 22; color: c.on ? O.acc : O.ink } T { x: 16; y: 58; width: parent.width - 24; text: c.modelData[2]; font.weight: Font.DemiBold } MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: root.mode = c.modelData[0]; onDoubleClicked: { root.mode = c.modelData[0]; root.shoot(); } } } } }
    P { text: root.modes.find(m => m[0] === root.mode)[3] + "." }
    Row { visible: root.mode === "all" && S.outputs.length > 1; spacing: 8; Repeater { model: S.outputs; Btn { required property var modelData; text: modelData.name + "  " + modelData.w + " × " + modelData.h; on: root.chosen.includes(modelData.name); onClicked: root.chosen = on ? root.chosen.filter(n => n !== modelData.name) : [...root.chosen, modelData.name] } } }
    Row { spacing: 14; Btn { tall: 42; icon: "camera"; strong: true; text: "Take screenshot"; onClicked: root.shoot() } T { height: 42; color: O.faint; font.pixelSize: 12; text: ["full", "all", "window"].includes(root.mode) ? "This window steps aside: switch to what you want within " + Math.max(1, S.conf.delay ?? 0) + " s" : "" } }
    Panel { width: parent.width - 0; Column { width: parent.width
        Line { title: "Wait before the picture"; hint: "Time to open a menu, for example"; Pick { options: [[0, "None"], [2, "2 s"], [3, "3 s"], [5, "5 s"], [10, "10 s"]]; value: S.conf.delay; onPicked: v => S.set("delay", v) } }
        Line { title: "Afterwards"; hint: S.conf.copy ? "The picture is also in the clipboard" : ""; Pick { options: [["save", "Save"], ["copy", "Clipboard only"], ["edit", "Edit"], ["pin", "Pin"]]; value: S.conf.after; onPicked: v => S.set("after", v) } }
        Line { title: "Format"; Pick { options: [["png", "PNG"], ["jpeg", "JPEG"], ["webp", "WebP"]]; value: S.conf.format; onPicked: v => S.set("format", v) } }
        Line { visible: S.conf.format !== "png"; title: "Quality"; hint: S.conf.format === "webp" ? "100 keeps every pixel" : ""; Knob { width: 240; from: 30; to: 100; step: 1; value: S.conf.quality ?? 92; onChosen: v => S.set("quality", v) } }
        Line { title: "Show the pointer"; Tog { on: S.conf.cursor ?? false; onFlipped: v => S.set("cursor", v) } }
        Line { title: "Shadow around windows"; hint: "On a transparent background, in PNG and WebP"; Tog { on: S.conf.shadow ?? false; onFlipped: v => S.set("shadow", v) } } } }
}
