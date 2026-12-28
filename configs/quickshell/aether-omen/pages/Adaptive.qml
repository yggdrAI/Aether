import QtQuick
import qs.core
import qs.ui
Page {
    id: root
    property var hist: []
    Component.onCompleted: D.ask({ do: "events" }, d => root.hist = (d ?? []).filter(e => e.kind === "profile").slice(0, 10))
    readonly property var l: D.live?.load ?? ({})
    readonly property var words: ({ gpu: "Heavy graphics", busy: "Heavy processor", dev: "Building software", idle: "Nobody is using it", light: "Light use" })
    readonly property var none: ["", "Leave it"]
    Panel { width: root.width - 10; title: "What you are doing"; icon: "neurology"; lit: D.conf.adapt ?? false; aside: root.l.since ? "for " + O.secs((D.live?.t ?? 0) - root.l.since) : ""
        Row { width: parent.width; spacing: 30; Column { width: 230; spacing: 4; T { text: root.words[root.l.is] ?? "–"; color: O.acc; font { pixelSize: 24; weight: Font.Light } } T { visible: root.l.seems !== root.l.is; text: "Now looks like: " + (root.words[root.l.seems] ?? "–"); color: O.dim; font.pixelSize: 12 } }
            Column { width: 300; Fact { name: "Processor, mean"; value: O.n(root.l.cpu, 0) + " %" } Fact { name: "Busier graphics chip, mean"; value: O.n(root.l.gpu, 0) + " %" } Fact { name: "Build tools"; value: O.n(root.l.dev, 0) + " %" } }
            P { width: parent.width - 620; visible: width > 150; text: "Plain rules on measured means, no guessing: a state counts only after it has lasted, so a short peak changes nothing. This is watched always, but profiles only change when you allow it below." } } }
    Flows {
        Panel { width: root.part(2); height: 370; title: "Rules"; Column { width: parent.width; spacing: 10; Flip { key: "adapt"; title: "Choose the profile for me"; note: "A game and the battery rule go first, your own choice always wins" }
            component Rule: Item { id: r; property string key; property string title; property string note; width: parent.width; height: 48; T { height: 24; text: r.title } T { y: 22; text: r.note; color: O.faint; font.pixelSize: 11 } Drop { anchors.right: parent.right; y: 6; options: [root.none, ...D.profiles.map(p => [p[0], p[1]])]; value: D.conf[r.key]; onPicked: v => D.set(r.key, v) } }
            Rule { key: "whenGpu"; title: "Heavy graphics"; note: "A graphics chip above 60 % on average" } Rule { key: "whenBusy"; title: "Heavy processor"; note: "All cores together above 60 % on average" } Rule { key: "whenDev"; title: "Building software"; note: "Compilers and build tools above 20 %" } Rule { key: "whenIdle"; title: "Nobody there"; note: "No use, next to no load" } } }
        Panel { width: root.part(2); height: 370; title: "Calm"; aside: "Against switching back and forth"; Column { width: parent.width; spacing: 6; Dial { key: "adaptHold"; title: "A state counts after"; unit: " s"; from: 5; to: 120; step: 5 } Dial { key: "adaptCool"; title: "At least this long between two changes"; unit: " s"; from: 30; to: 600; step: 10 } Dial { key: "adaptIdle"; title: "Nobody there after"; unit: " min"; from: 1; to: 60 } Fact { name: "In force now"; value: D.named(D.profile.id) } Fact { name: "Your own choice"; value: D.named(D.profile.base) } Fact { name: "Reason"; value: ({ game: "a game is running", battery: "on battery" })[D.profile.over] ?? (D.profile.over ? "these rules: " + (root.words[D.profile.over] ?? "").toLowerCase() : "chosen by you") } } } }
    Panel { width: root.width - 10; title: "Changes"; Column { width: parent.width; T { visible: !root.hist.length; text: "No change since the service started"; color: O.faint } Repeater { model: root.hist; Fact { required property var modelData; name: modelData.text; value: O.when(modelData.t) } } } }
}
