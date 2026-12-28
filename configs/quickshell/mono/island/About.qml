import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.status

// The same, opened: more about it and what can be done
Item {
    id: root
    property var d: null
    property bool shown: true
    readonly property string kind: d?.kind ?? ""
    readonly property var dev: kind === "bluetooth" ? Net.btConnected.find(x => x.address === d.id) ?? null : null
    readonly property string file: d?.file ?? ""
    readonly property string title: kind === "battery" ? Power.percent + " %" : kind === "wifi" ? (Net.wired ? "Ethernet" : Net.network?.name ?? (Net.wifiOn ? "Not connected" : "Wi-Fi off")) : kind === "bluetooth" ? d.title : kind === "download" ? file.split("/").pop() : kind === "recording" ? (Recorder.paused ? "Recording paused" : "Recording the screen") : kind === "loading" ? "Downloading" : ""
    readonly property string sub: kind === "battery" ? [Power.status, Power.time].filter(x => x).join("  ·  ") : kind === "wifi" ? (Net.wired ? "Connected" : Net.network ? "Signal " + Math.round(Net.strength * 100) + " %" : "") : kind === "bluetooth" ? (dev ? "Connected" + (dev.batteryAvailable ? `  ·  Battery ${Math.round(dev.battery * 100)} %` : "") : "Disconnected") : kind === "download" ? "Downloaded to " + file.split("/").slice(-2, -1) : kind === "recording" ? (Recorder.state === "saving" ? "Saving" : Recorder.time) : kind === "loading" ? Object.keys(Island.loading).map(f => f.split("/").pop().replace(Island.half, "")).filter(n => !/^Unconfirmed/.test(n)).join(", ") || "Browser does not say its name yet" : ""
    readonly property string icon: kind === "wifi" ? Net.line : kind === "bluetooth" ? (/head|audio/.test(d?.icon ?? "") ? "headphones" : "bluetooth") : kind === "download" ? "download_done" : kind === "loading" ? "download" : "circle-dot"
    // [words, what it does]; the first is the likely one
    readonly property var acts: kind === "battery" ? [["Battery", () => menu("battery")]] : kind === "wifi" ? [["Networks", () => menu("wifi")]]
        : kind === "bluetooth" ? [["Devices", () => menu("bluetooth")], ...(dev ? [["Disconnect", () => { dev.disconnect(); Island.close(); }]] : [])]
        : kind === "download" ? [["Open", () => run(["xdg-open", file])], ["Show in folder", () => run(["dolphin", "--select", file])]]
        : kind === "loading" ? [["Open folder", () => run(["xdg-open", Island.folder])]] : kind === "recording" ? [["Stop", () => { Recorder.stop(); Island.close(); }], ...(Recorder.capture ? [[Recorder.paused ? "Resume" : "Pause", () => Recorder.pause()]] : [])] : []
    function menu(page: string): void { const s = Ui.here(); Island.close(); Ui.toggleFlyout(page, s.width - 120); }
    function run(args: var): void { Panels.app(args); Island.close(); }
    implicitWidth: 340; implicitHeight: 118
    Rectangle { x: 18; y: 17; width: 38; height: 38; radius: 19; color: Tint.w(0.1)
        Glyph { visible: root.kind !== "battery"; anchors.centerIn: parent; size: 18; name: root.icon; color: root.kind === "recording" ? Tint.red : Tint.w(0.95) }
        BatteryGlyph { visible: root.kind === "battery"; anchors.centerIn: parent; color: Power.critical ? Tint.red : Power.low ? Tint.amber : Tint.w(0.95) } }
    Words { x: 68; y: 18; width: root.width - 90; text: root.title; font.pixelSize: 14; elide: root.kind === "download" ? Text.ElideMiddle : Text.ElideRight }
    Words { x: 68; y: 38; width: root.width - 90; text: root.sub; color: Tint.w(0.58); font { pixelSize: 12; weight: Font.Medium } }
    Row { x: 18; y: 70; spacing: 8; Repeater { model: root.acts; Word { required property var modelData; required property int index; strong: index === 0; text: modelData[0]; onClicked: modelData[1]() } } }
}
