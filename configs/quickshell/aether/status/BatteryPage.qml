import QtQuick
import Quickshell.Services.UPower
import qs.components
import qs.services
import qs.popup

Column {
    spacing: 10
    Item {
        width: parent.width; height: 36
        Label { x: 4; height: 36; text: Power.percent + "%"; font { pixelSize: 28; weight: Font.Light } }
        Column {
            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
            Label { anchors.right: parent.right; text: Power.status; font { pixelSize: 12; weight: Font.DemiBold } }
            Label { anchors.right: parent.right; text: Power.time; visible: text !== ""; font.pixelSize: 11; color: Theme.textMuted }
        }
    }
    Rectangle {
        x: 4; width: parent.width - 8; height: 4; radius: 2; color: Theme.ink(0.13)
        Rectangle { height: 4; radius: 2; color: Power.critical ? Tone.bad : Power.low ? Tone.warn : Tone.on; width: parent.width * Power.percent / 100 }
    }
    Column {
        width: parent.width
        Fact { name: Power.charging ? "Charging at" : "Using"; value: Power.cell && Math.abs(Power.cell.changeRate) > 0.1 ? Math.abs(Power.cell.changeRate).toFixed(1) + " W" : "" }
        Fact { name: "Energy"; value: Power.cell ? `${Power.cell.energy.toFixed(1)} of ${Power.cell.energyCapacity.toFixed(1)} Wh` : "" }
        Fact { name: "Battery health"; value: Power.health }
    }
    PowerModes {}
}
