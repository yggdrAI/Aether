import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.components
import qs.core
import qs.ui
// PipeWire: devices, every program's loudness and where it plays, microphone, equalizer
Page {
    id: root
    spacing: 22
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var outs: nodes.filter(n => n.isSink && !n.isStream && !n.name.includes(".aether-sonora"))
    readonly property var ins: nodes.filter(n => !n.isSink && !n.isStream && !n.name.includes(".aether-sonora"))
    readonly property var apps: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream && !n.name.includes(".aether-sonora"))
    property var routes: S.none
    readonly property bool wide: width > 1000
    PwObjectTracker { objects: [...root.outs, ...root.ins, ...root.apps] }
    onAppsChanged: ask.restart(); Component.onCompleted: ask.restart()
    Timer { id: ask; interval: 250; onTriggered: S.ask("routes", {}, r => { if (r.ok) root.routes = r.data; }) }
    function glyph(n: var): string { const s = (n?.name ?? "") + (n?.description ?? ""); return /head|bluez|stinger|buds/i.test(s) ? "headphones" : /hdmi|displayport/i.test(s) ? "tv" : n?.isSink ? "speaker" : "mic"; }
    component Loud: Item { id: lo; property var node; implicitHeight: 4; PwNodePeakMonitor { id: pk; node: lo.node; enabled: lo.visible && root.visible && !!lo.node } property real v: pk.peak > 0.002 ? Math.min(1, 1 + 20 * Math.log(pk.peak) / Math.LN10 / 54) : 0; Behavior on v { NumberAnimation { duration: Theme.ms(90) } } Rectangle { anchors.fill: parent; radius: 2; color: O.ink_(0.09) } Rectangle { height: 4; radius: 2; width: parent.width * lo.v; color: lo.v > 0.96 ? "#ff5a48" : O.ink_(0.75) } }
    component Dev: Item { id: dv; required property var modelData; property bool on: false; property bool mic: false; signal chosen(); width: parent.width; height: on ? 88 : 46; Behavior on height { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } } clip: true
        Rectangle { anchors.fill: parent; radius: 14; color: O.ink_(dv.on ? 0.08 : dm.containsMouse ? 0.05 : 0) } MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: dv.chosen() }
        Icon { x: 14; height: 46; name: root.glyph(dv.modelData); size: 20; fill: dv.on ? 1 : 0; color: dv.on ? O.ink : O.dim } T { x: 46; width: parent.width - 80; height: 46; text: dv.modelData.description || dv.modelData.nickname || dv.modelData.name; color: dv.on ? O.ink : O.dim; font.weight: dv.on ? Font.DemiBold : Font.Medium } Icon { visible: dv.on; anchors { right: parent.right; rightMargin: 14 } height: 46; name: "check"; size: 18 }
        G { visible: dv.on; x: 6; y: 44; size: 18; icon: dv.modelData.audio?.muted ? dv.mic ? "mic_off" : "volume_off" : dv.mic ? "mic" : "volume_up"; onClicked: dv.modelData.audio.muted = !dv.modelData.audio.muted } Bar { visible: dv.on; x: 48; y: 46; width: parent.width - 112; value: dv.modelData.audio?.volume ?? 0; onMoved: v => dv.modelData.audio.volume = v } T { visible: dv.on; anchors { right: parent.right; rightMargin: 14 } y: 46; height: 24; text: Math.round((dv.modelData.audio?.volume ?? 0) * 100) + "%"; color: O.dim }
        Loud { visible: dv.on; x: 48; y: 74; width: parent.width - 112; node: dv.on ? dv.modelData : null } }
    component Head: T { font { family: O.display; pixelSize: 20; weight: Font.DemiBold } height: 34 }
    Row { width: parent.width; spacing: 30
        Column { width: (parent.width - 30) / 2; spacing: 4; Head { text: "Output" } Repeater { model: root.outs; Dev { on: Pipewire.defaultAudioSink === modelData; onChosen: Pipewire.preferredDefaultAudioSink = modelData } } T { visible: !root.outs.length; text: "No output device"; color: O.dim } }
        Column { width: (parent.width - 30) / 2; spacing: 4; Head { text: "Microphone" } Repeater { model: root.ins; Dev { mic: true; on: Pipewire.defaultAudioSource === modelData; onChosen: Pipewire.preferredDefaultAudioSource = modelData } } T { visible: !root.ins.length; text: "No microphone"; color: O.dim } } }
    Column { width: parent.width; spacing: 4; Head { text: "Programs" } T { visible: !root.apps.length; text: "No program is playing sound"; color: O.dim }
        Repeater { model: root.apps; Item { id: ap; required property var modelData; readonly property var p: modelData.properties ?? S.none; readonly property string to: root.routes[modelData.id] ?? ""; readonly property var dev: root.outs.find(o => o.name === to); width: parent.width; height: 62
            Rectangle { anchors.fill: parent; radius: 14; color: O.ink_(0.035) }
            readonly property var entry: DesktopEntries.heuristicLookup(p["application.process.binary"] || p["application.name"] || modelData.name) ?? null
            T { x: 18; y: 10; width: 180; text: ap.entry?.name ?? (ap.p["application.name"] || ap.modelData.description || ap.modelData.name); font.weight: Font.DemiBold } Loud { x: 18; y: 40; width: 170; node: ap.modelData }
            G { x: 206; y: 13; size: 18; icon: ap.modelData.audio?.muted ? "volume_off" : "volume_up"; onClicked: ap.modelData.audio.muted = !ap.modelData.audio.muted } Bar { x: 248; y: 19; width: parent.width - 248 - 300; value: ap.modelData.audio?.volume ?? 0; onMoved: v => ap.modelData.audio.volume = v } T { x: parent.width - 292; y: 19; width: 44; height: 24; text: Math.round((ap.modelData.audio?.volume ?? 0) * 100) + "%"; color: O.dim }
            Btn { id: rb; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } width: Math.min(implicitWidth, 220); clip: true; text: ap.dev ? ap.dev.description.slice(0, 22) : "Normal output"; onClicked: { const q = mapToItem(null, 0, 40), go = t => S.ask("route", { node: ap.modelData.id, target: t }, () => ask.restart()); Nav.menu = { x: q.x, y: q.y, items: [[ap.to ? "" : "check", "Normal output", () => go(null)], ...root.outs.map(o => [ap.to === o.name ? "check" : "", o.description || o.name, () => go(o.name)])] }; } } } } }
    Column { width: parent.width; spacing: 10
        Item { width: parent.width; height: 38; Head { text: "Equalizer" } Row { anchors.right: parent.right; spacing: 14; T { height: 34; text: S.conf.eq ? S.conf.eqName : "Off"; color: O.dim } Rectangle { y: 5; width: 42; height: 24; radius: 12; color: S.conf.eq ? O.ink : O.ink_(0.14); Rectangle { y: 3; x: S.conf.eq ? 21 : 3; width: 18; height: 18; radius: 9; color: S.conf.eq ? O.dark : O.ink; Behavior on x { NumberAnimation { duration: Theme.ms(200); easing.type: Easing.OutCubic } } } MouseArea { anchors.fill: parent; onClicked: S.set("eq", !S.conf.eq) } } } }
        T { width: parent.width; wrapMode: Text.Wrap; color: O.dim; font.pixelSize: 12; text: "Changes everything that plays on this computer, Spotify too. Raising a band lowers the whole a little, so that nothing distorts." }
        Item { width: parent.width; height: 210; opacity: S.conf.eq ? 1 : 0.45; Behavior on opacity { NumberAnimation { duration: Theme.ms(200) } }
            Rectangle { anchors.fill: parent; radius: 18; color: O.ink_(0.035) } Rectangle { x: 20; y: 91; width: parent.width - 40; height: 1; color: O.line }
            Repeater { model: 10; Item { id: bn; required property int index; property real g: S.conf.eqGains?.[index] ?? 0; property real pull: -99; readonly property real v: pull > -99 ? pull : g; x: 20 + index * (parent.width - 40) / 10; width: (parent.width - 40) / 10; height: 210
                T { y: 6; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: (bn.v > 0 ? "+" : "") + bn.v.toFixed(Math.abs(bn.v % 1) > 0.05 ? 1 : 0); color: bn.v ? O.ink : O.faint; font.pixelSize: 11 } Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 28; width: 4; height: 128; radius: 2; color: O.ink_(0.1) } Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 4; radius: 2; color: O.ink; y: 92 - Math.max(0, bn.v) * 64 / 12; height: Math.abs(bn.v) * 64 / 12 }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 92 - bn.v * 64 / 12 - 9; width: 18; height: 18; radius: 9; color: O.ink; scale: bm.containsMouse || bm.pressed ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: Theme.ms(120) } } Behavior on y { enabled: !bm.pressed; NumberAnimation { duration: Theme.ms(220); easing.type: Easing.OutCubic } } }
                T { y: 176; width: parent.width; horizontalAlignment: Text.AlignHCenter; readonly property int hz: S.info.bands?.[bn.index] ?? 0; text: hz >= 1000 ? hz / 1000 + " kHz" : hz + " Hz"; color: O.dim; font.pixelSize: 11 }
                function put(v: real): void { const g = [...S.conf.eqGains]; g[index] = Math.round(v * 2) / 2; S.set("eqName", "My own"); S.set("eqGains", g); }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; preventStealing: true; function at(y) { return Math.max(-12, Math.min(12, Math.round((92 - y) * 12 / 64 * 2) / 2)); } onPressed: e => bn.pull = at(e.y); onPositionChanged: e => { if (pressed) { bn.pull = at(e.y); slow.start(); } } onReleased: { slow.stop(); bn.put(bn.pull); bn.pull = -99; } onDoubleClicked: bn.put(0) } Timer { id: slow; interval: 80; onTriggered: if (bn.pull > -99) bn.put(bn.pull) } } } }
        Flow { width: parent.width; spacing: 8; Repeater { model: Object.keys(S.info.presets ?? {}); Btn { required property string modelData; text: modelData; strong: S.conf.eq && S.conf.eqName === modelData; onClicked: { S.set("eqName", modelData); S.set("eqGains", S.info.presets[modelData]); if (!S.conf.eq) S.set("eq", true); } } } } }
    Sw { width: parent.width; title: "Even loudness"; sub: "Songs of your library sound equally loud, if their files carry ReplayGain values"; on: S.conf.levelled ?? false; onFlipped: v => S.set("levelled", v) }
}
