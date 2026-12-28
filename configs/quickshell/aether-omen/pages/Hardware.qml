import QtQuick
import qs.core
import qs.ui
import qs.components
// What this laptop really offers, checked while running
Page {
    id: root
    readonly property real half: (width - 24) / 2
    readonly property var c: D.caps
    readonly property var list: [["Three firmware power modes", (D.profile.power?.choices ?? "").split(" ").length > 2, D.profile.power?.choices || "None"], ["Processor preference and boost", !!D.profile.power?.epp, "Through the power service"], ["Heat of every core", (D.cpu.heat ?? []).length > 0, "From the Radeon's telemetry"], ["Chip power", D.cpu.watts !== null, "Whole chip, without administrator rights"], ["Both fan speeds", D.fans[0] !== null && D.fans[0] !== undefined, "From the HP sensors"], ["Fans at full speed", !!c.fanControl, c.fanHelper ? "Installed" : "Possible, not installed"], ["RTX telemetry", D.nv.state !== "none" && D.nv.state !== "error", "While the card is awake"], ["SSD health", !!D.slow.smart, "Through UDisks"],
        ["Fan curves", false, "Left out: a wrong one can overheat it"], ["RTX power limit", false, "The driver offers no setting on this laptop"], ["Voltages", false, "Read only for the Radeon; no control"], ["Charge limit", !!c.chargeLimit, "The firmware does not offer it"], ["Battery cycles and heat", !!D.bat.cycles, "The firmware does not report them"], ["RTX fan percentage", false, "Reported as fan speed by the laptop instead"], ["Extreme profile", false, "Nothing above performance in the firmware"]]
    Flows {
        Panel { width: root.part(2); height: 560; title: "Available and not"; icon: "fact_check"; Column { width: parent.width; Repeater { model: root.list; Item { id: i; required property var modelData; width: parent.width; height: 32; Icon { height: 32; name: i.modelData[1] ? "check_circle" : "do_not_disturb_on"; size: 17; color: i.modelData[1] ? O.ink : O.faint } T { x: 28; height: 32; text: i.modelData[0]; color: i.modelData[1] ? O.ink : O.dim } T { anchors.right: parent.right; height: 32; width: Math.min(implicitWidth, parent.width - 230); text: i.modelData[2]; color: O.faint; font.pixelSize: 11; horizontalAlignment: Text.AlignRight } } } } }
        Column { width: root.part(2); spacing: 14
            Panel { width: parent.width; title: "This laptop"; icon: "laptop_windows"; Column { width: parent.width; Fact { name: "Model"; value: root.c.machine ?? "–" } Fact { name: "BIOS"; value: root.c.bios ?? "–" } Fact { name: "Linux"; value: root.c.kernel ?? "–" } Fact { name: "Processor"; value: root.c.cpu ?? "–" } Fact { name: "Graphics"; value: root.c.gpu || "–" } Fact { name: "NVIDIA driver"; value: root.c.driver || "–" } Fact { name: "Screen"; value: D.slow.hz ? O.n(D.slow.hz, 0) + " Hz" : "–" } } }
            Panel { width: parent.width; title: "This app"; icon: "settings"; Column { width: parent.width; spacing: 6; Flip { key: "smooth"; title: "Flowing graphs"; note: "Off: they step once a second. Always off on battery" } Dial { key: "idle"; title: "Look at the hardware, with no window open, every"; unit: " s"; from: 2; to: 30 } } } } }
}
