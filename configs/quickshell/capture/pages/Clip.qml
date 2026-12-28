import QtQuick
import QtMultimedia
import qs.core
import qs.ui
// One recording: play, cut, turn into a GIF
Item {
    id: root
    property var r: null
    readonly property bool moving: r?.kind === "gif"
    property real a: 0
    property real b: 0
    readonly property real len: r?.duration ?? 0
    property bool working: false
    property string made: ""
    property real madeSize: 0
    focus: true; Keys.onSpacePressed: if (!moving) (mp.playing ? mp.pause() : mp.play())
    function load(): void { S.ask({ do: "get", id: Nav.id }, (d, e) => { if (d) { r = d; a = 0; b = d.duration ?? 0; made = ""; } else { S.say(e, true); Nav.go("library"); } }); }
    Component.onCompleted: load()
    Connections { target: Nav; function onIdChanged() { if (Nav.page === "clip") root.load(); } }
    function gif(preview: bool): void { working = true; S.ask({ do: "gif", id: r.id, from: a, to: b, preview }, (d, e) => { working = false; if (e) S.say(e, true); else if (preview) { made = d.path; madeSize = d.size; } else { S.say("Saved, " + O.bytes(d.size)); Nav.go("clip", d.id); } }); }
    Item { x: 24; y: 14; width: parent.width - 42; height: 58; Btn { y: 12; icon: "arrow-up"; rotation: -90; tip: "Library"; bare: true; onClicked: Nav.go("library", root.r?.id ?? 0) } T { x: 44; y: 10; width: parent.width - 440; text: O.base(root.r?.path ?? ""); font { family: O.display; pixelSize: 18; weight: Font.DemiBold } } N { x: 44; y: 34; text: root.r ? [root.r.w ? root.r.w + " × " + root.r.h : "", root.r.fps ? root.r.fps + " fps" : "", O.bytes(root.r.size), root.r.audio].filter(x => x).join("   ") : "" }
        Row { anchors.right: parent.right; y: 12; spacing: 8; Btn { icon: "copy"; tip: "Copy the file"; onClicked: S.go({ do: "copy", id: root.r.id }, () => S.say("File copied")) } Btn { icon: "external-link"; tip: "Open with the usual program"; onClicked: S.go({ do: "open", id: root.r.id }) } Btn { icon: "folder-open"; tip: "Show in the file manager"; onClicked: S.go({ do: "reveal", id: root.r.id }) } Btn { icon: "trash-2"; danger: true; tip: "Move to the trash"; onClicked: S.confirm({ title: "Move this to the trash?", text: O.base(root.r.path), yes: "Move to trash", danger: true }, () => { mp.stop(); S.go({ do: "delete", id: root.r.id }, () => Nav.go("library")); }) } } }
    Rectangle { id: stage; x: 24; y: 82; width: parent.width - 48; height: parent.height - y - (root.moving ? 24 : 190); radius: 14; color: "#060709"; clip: true
        MediaPlayer { id: mp; source: root.r && !root.moving && !root.r.gone ? O.url(root.r.path) : ""; videoOutput: vo; audioOutput: AudioOutput {} onSourceChanged: if (source != "") pause(); onPositionChanged: if (playing && position / 1000 >= root.b - 0.02 && root.b < root.len - 0.05) { pause(); position = root.a * 1000; } onErrorOccurred: (e, t) => S.say("This file cannot be played: " + t, true) }
        VideoOutput { id: vo; visible: !root.made && !root.moving; anchors { fill: parent; margins: 6 } } AnimatedImage { visible: root.moving || !!root.made; anchors { fill: parent; margins: 6 } fillMode: Image.PreserveAspectFit; source: O.url(root.made || (root.moving && root.r ? root.r.path : "")); cache: false }
        L { visible: root.r?.kind === "audio"; anchors.centerIn: parent; name: "music"; size: 54; color: O.faint } MouseArea { anchors.fill: parent; onClicked: if (root.made) root.made = ""; else if (!root.moving) (mp.playing ? mp.pause() : mp.play()) }
        Rectangle { visible: !!root.made; anchors { left: parent.left; top: parent.top; margins: 14 } width: pv.implicitWidth + 22; height: 26; radius: 9; color: "#d90a0c0f"; N { id: pv; anchors.centerIn: parent; color: O.ink; text: "Preview, " + O.bytes(root.madeSize) + ". Click to go back" } } }
    Column { visible: !root.moving && root.r !== null; x: 24; y: stage.y + stage.height + 14; width: stage.width; spacing: 14
        Row { spacing: 12; width: parent.width; Btn { icon: mp.playing ? "pause" : "play"; tip: "Play or pause"; keys: "Space"; onClicked: mp.playing ? mp.pause() : mp.play() } N { width: 96; height: 32; text: O.secs(mp.position / 1000) + " / " + O.secs(root.len); color: O.ink }
            Item { id: tl; width: parent.width - 152; height: 32; readonly property real k: root.len > 0 ? width / root.len : 0
                Rectangle { y: 13; width: parent.width; height: 6; radius: 3; color: O.ink_(0.12) } Rectangle { y: 13; x: root.a * tl.k; width: (root.b - root.a) * tl.k; height: 6; radius: 3; color: O.acc_(0.75) } Rectangle { x: mp.position / 1000 * tl.k - 1; y: 6; width: 2; height: 20; color: O.ink }
                MouseArea { anchors.fill: parent; function to(x: real): void { mp.position = Math.max(0, Math.min(root.len, x / tl.k)) * 1000; } onPressed: e => to(e.x); onPositionChanged: e => { if (pressed) to(e.x); } }
                Repeater { model: 2; Rectangle { id: g; required property int index; x: (index ? root.b : root.a) * tl.k - 5; y: 4; width: 10; height: 24; radius: 5; color: O.acc; MouseArea { anchors { fill: parent; margins: -5 } preventStealing: true; cursorShape: Qt.SizeHorCursor; onPositionChanged: e => { if (!pressed) return; const t = Math.max(0, Math.min(root.len, mapToItem(tl, e.x, 0).x / tl.k)); if (g.index) root.b = Math.max(root.a + 0.2, t); else root.a = Math.min(root.b - 0.2, t); mp.position = t * 1000; } } } } } }
        Row { spacing: 10; Btn { icon: "scissors"; text: "Save this part"; tip: "Without encoding again: it may start up to 2 s earlier"; enabled: root.a > 0.05 || root.b < root.len - 0.05; onClicked: S.go({ do: "trim", id: root.r.id, from: root.a, to: root.b }, d => { S.say("Saved as " + O.base(d.path)); Nav.go("clip", d.id); }) } N { height: 32; text: O.secs(root.b - root.a) + " chosen" } }
        Row { visible: root.r?.kind === "record"; spacing: 10; Pick { options: [["gif", "GIF"], ["webp", "WebP"]]; value: S.conf.gifFormat; onPicked: v => { S.set("gifFormat", v); root.made = ""; } } Drop { width: 92; options: [10, 15, 20, 25, 30].map(f => [f, f + " fps"]); value: S.conf.gifFps; onPicked: v => S.set("gifFps", v) } Drop { width: 122; options: [[0, "Full width"], ...[1200, 800, 640, 480, 320].map(w => [w, w + " wide"])]; value: S.conf.gifWidth; onPicked: v => S.set("gifWidth", v) } T { height: 30; text: "Quality"; color: O.dim; font.pixelSize: 12 } Knob { width: 150; label: 34; from: 1; to: 100; step: 1; value: S.conf.gifQuality ?? 80; onChosen: v => S.set("gifQuality", v) } Btn { icon: "eye"; text: root.working ? "Working" : "Preview"; enabled: !root.working; onClicked: root.gif(true) } Btn { icon: "film"; strong: true; text: "Save " + (S.conf.gifFormat === "webp" ? "WebP" : "GIF"); enabled: !root.working; onClicked: { mp.pause(); root.gif(false); } } } }
}
