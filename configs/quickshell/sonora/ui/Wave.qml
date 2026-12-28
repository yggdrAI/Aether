import QtQuick
import qs.core
import qs.components
// Progress as the real outline of the track. Spotify gives no sound data, so its tracks get a plain line.
Item {
    id: root
    property var peaks: []
    property int of: -1
    readonly property int id: S.spot ? -1 : S.track?.id ?? -1
    onIdChanged: load()
    Component.onCompleted: load()
    function load(): void { if (of === id) return; peaks = []; of = id; if (id < 0) return; const i = id; S.ask("peaks", { id: i }, r => { if (r.ok && root.id === i) root.peaks = r.data; }); }
    readonly property real at: S.len > 0 ? S.pos / S.len : 0
    property real pull: -1
    readonly property real hover: m.containsMouse && S.canSeek ? Math.max(0, Math.min(1, m.mouseX / width)) : -1
    readonly property int bars: Math.max(20, Math.min(240, Math.floor(width / 5)))
    implicitHeight: 44
    Repeater { model: root.peaks.length ? root.bars : 0; Rectangle { id: br; required property int index; readonly property real f: (index + 0.5) / root.bars; readonly property real v: root.peaks[Math.floor(f * root.peaks.length)] / 100
        x: index * root.width / root.bars; width: Math.max(1.5, root.width / root.bars - 2); height: Math.max(3, v * root.height * grow); property real grow: 0; anchors.verticalCenter: parent.verticalCenter; radius: width / 2
        color: f <= (root.pull >= 0 ? root.pull : root.at) ? O.ink : root.hover >= f ? O.ink_(0.42) : O.ink_(0.2)
        Component.onCompleted: up.start(); SequentialAnimation { id: up; PauseAnimation { duration: br.index * 1.6 } NumberAnimation { target: br; property: "grow"; from: 0; to: 1; duration: Theme.ms(420); easing.type: Easing.OutCubic } } } }
    Rectangle { visible: !root.peaks.length; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: O.ink_(0.16); Rectangle { width: parent.width * (root.pull >= 0 ? root.pull : root.at); height: 4; radius: 2; color: O.ink } }
    Rectangle { visible: root.hover >= 0; x: Math.max(0, Math.min(parent.width - width, m.mouseX - width / 2)); y: -26; width: tt.implicitWidth + 14; height: 22; radius: 7; color: "#f01b1c20"; T { id: tt; anchors.centerIn: parent; text: S.time(root.hover * S.len); font.pixelSize: 11 } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; enabled: S.canSeek; onPressed: root.pull = root.hover; onPositionChanged: if (pressed) root.pull = root.hover; onReleased: { S.ctl("seek", root.pull * S.len); root.pull = -1; } }
}
