import QtQuick
import qs.core
import qs.ui
import qs.components
Page {
    id: root
    readonly property real half: (width - 24) / 2
    readonly property var games: D.conf.games ?? []
    Panel { width: parent.width; visible: !!D.profile.over; title: D.profile.over === "game" ? D.profile.game + " is running" : D.profile.over === "battery" ? "Running on battery" : D.profile.over === "low" ? "The battery is nearly empty" : "Chosen from what you are doing"; icon: "auto_mode"; T { width: parent.width; height: 24; color: O.dim; text: D.named(D.profile.id) + " is on for now. Afterwards " + D.named(D.profile.base) + " comes back. Choosing a profile yourself always wins." } }
    Flows {
        Panel { width: root.part(2); height: 558; title: "Games"; icon: "sports_esports"
            Column { width: parent.width; spacing: 6
                Flip { key: "game"; title: "Switch when a game starts"; note: "And back to your own choice when it closes" }
                Row { spacing: 10; T { height: 30; text: "To"; color: O.dim } Pick { options: [["balanced", "Balanced"], ["performance", "Performance"], ["gaming", "Gaming"]]; value: D.conf.gameProfile; onPicked: v => D.set("gameProfile", v) } }
                Flip { key: "steam"; title: "Every Steam game"; note: "Without naming each one" }
                Flip { key: "gameAcOnly"; title: "Only when plugged in" }
                Flip { key: "gameRecord"; title: "Record every game"; note: "Kept under Telemetry Replay" }
                Rectangle { width: parent.width; height: 34; radius: 10; color: O.ink_(0.06); border { width: 1; color: add.activeFocus ? O.ink_(0.35) : O.line }
                    TextInput { id: add; x: 12; width: parent.width - 60; height: parent.height; verticalAlignment: TextInput.AlignVCenter; color: O.ink; clip: true; maximumLength: 64; font { family: O.font; pixelSize: 13 } onAccepted: { const t = text.trim().split(/[\\/]/).pop(); if (t && !root.games.includes(t)) D.set("games", [...root.games, t]); text = ""; } }
                    T { visible: !add.text; x: 12; height: parent.height; text: "Program name, for example cs2 or Hades2.exe"; color: O.faint; font.pixelSize: 12 }
                    Icon { anchors { right: parent.right; rightMargin: 10 } height: parent.height; name: "add"; size: 18; color: O.dim; MouseArea { anchors.fill: parent; onClicked: add.accepted() } } }
                Flow { width: parent.width; height: 100; clip: true; spacing: 6; Repeater { model: root.games; Rectangle { id: g; required property string modelData; width: gt.implicitWidth + 40; height: 28; radius: 9; color: O.ink_(0.09); T { id: gt; x: 11; height: 28; text: g.modelData; font.pixelSize: 12 } Icon { anchors { right: parent.right; rightMargin: 8 } height: 28; name: "close"; size: 15; color: O.dim; MouseArea { anchors.fill: parent; onClicked: D.set("games", root.games.filter(x => x !== g.modelData)) } } } } } } }
        Column { width: root.part(2); spacing: 14
            Panel { width: parent.width; height: 316; title: "Battery"; icon: "power_off"; Column { width: parent.width; spacing: 8; Flip { key: "unplug"; title: "Switch when unplugged"; note: "And back when the charger returns" } Row { spacing: 10; T { height: 30; text: "To"; color: O.dim } Pick { options: [["saver", "Battery Saver"], ["extreme", "Extreme"], ["silent", "Silent"]]; value: D.conf.unplugProfile; onPicked: v => D.set("unplugProfile", v) } } Flip { key: "low"; title: "Extreme Battery when nearly empty"; note: "Until the charger is back" } Dial { key: "lowAt"; title: "Nearly empty means"; unit: " %"; from: 5; to: 50; step: 5 } Flip { key: "awayDim"; title: "Dim when nobody is there"; note: "On battery: nearly dark after 2 minutes, off after 5" } } }
            Panel { width: parent.width; height: 228; title: "Watch over"; icon: "visibility"; Column { width: parent.width; spacing: 6; Flip { key: "drain"; title: "Unusual battery drain"; note: "Strong drain for 3 minutes although little is running" } Dial { key: "drainWatts"; title: "More than"; unit: " W"; from: 10; to: 90; step: 5 } T { height: 40; width: parent.width; wrapMode: Text.Wrap; text: "Heat limits are under Thermals."; color: O.faint; font.pixelSize: 11 } } } } }
    Panel { width: parent.width; title: "Greedy programs"; icon: "speed"
        Column { width: parent.width; spacing: 8; Flip { key: "hog"; title: "Tell me when a program takes too much"; note: "Nothing is ever closed for you" } Row { id: d; width: parent.width; spacing: 30; readonly property real w: (width - 60) / 3; Item { width: d.w; height: 48; Dial { key: "hogCpu"; title: "Share of the processor"; unit: " %"; from: 5; to: 100; step: 5 } } Item { width: d.w; height: 48; Dial { key: "hogMinutes"; title: "For"; unit: " min"; from: 1; to: 60 } } Item { width: d.w; height: 48; Dial { key: "memLow"; title: "Or less free memory than"; unit: " %"; from: 2; to: 40 } } } } }
}
