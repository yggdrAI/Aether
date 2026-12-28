import QtQuick
import qs.components
import qs.core
// The player at the foot of the window; its line of progress is the shape of the song
Item {
    id: root
    signal mini()
    signal full()
    property bool filled: false
    readonly property bool tight: width < 860
    height: 116; visible: opacity > 0; opacity: S.track ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.ms(260) } }
    T { x: 2; y: 12; width: 44; height: 24; text: S.time(S.pos); color: O.dim; font.pixelSize: 12 }
    Wave { id: wv; x: 52; y: 4; width: parent.width - 104; height: 40 }
    T { x: parent.width - 46; y: 12; width: 44; height: 24; horizontalAlignment: Text.AlignRight; text: S.time(S.len); color: O.dim; font.pixelSize: 12 }
    Row { y: 56; width: root.width * 0.3; spacing: 12; opacity: Nav.page === "now" ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Theme.ms(200) } }
        Art { width: 48; height: 48; radius: S.spot ? 4 : 10; source: S.url(S.cover); MouseArea { anchors.fill: parent; onClicked: Nav.page = "now" } }
        Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; spacing: 2; T { width: parent.width; text: S.track?.title ?? ""; font { pixelSize: 14; weight: Font.DemiBold } } T { width: parent.width; text: S.track?.artist ?? ""; color: O.dim; font.pixelSize: 12 } } }
    Row { y: 52; anchors.horizontalCenter: parent.horizontalCenter; spacing: root.tight ? 4 : 12
        G { anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; size: 19; on: S.cur.shuffle ?? false; onClicked: S.ctl("shuffle", !S.cur.shuffle); hint: "Shuffle" }
        G { anchors.verticalCenter: parent.verticalCenter; icon: "skip_previous"; size: 26; enabled: !S.spot || (S.sp.canPrevious ?? false); onClicked: S.ctl("previous") }
        G { icon: S.playing ? "pause" : "play_arrow"; size: 30; solid: true; onClicked: S.ctl("toggle") }
        G { anchors.verticalCenter: parent.verticalCenter; icon: "skip_next"; size: 26; enabled: !S.spot || (S.sp.canNext ?? false); onClicked: S.ctl("next") }
        G { anchors.verticalCenter: parent.verticalCenter; readonly property string r: S.cur.repeat ?? "none"; icon: r === "one" ? "repeat_one" : "repeat"; size: 19; on: r !== "none"; hint: r === "none" ? "Repeat" : r === "all" ? "Repeats everything" : "Repeats this one"; onClicked: S.ctl("repeat", r === "none" ? "all" : r === "all" ? "one" : "none") } }
    Row { y: 56; anchors.right: parent.right; spacing: 4
        G { visible: !S.spot && !root.tight; anchors.verticalCenter: parent.verticalCenter; icon: "favorite"; size: 19; fill: S.track?.fav ?? false; onClicked: S.ask("fav", { id: S.track.id, on: !S.track.fav }) }
        G { anchors.verticalCenter: parent.verticalCenter; property real was: 0.7; icon: (S.cur.volume ?? 0) < 0.01 ? "volume_off" : S.cur.volume < 0.5 ? "volume_down" : "volume_up"; size: 20; onClicked: { if (S.cur.volume > 0.01) { was = S.cur.volume; S.ctl("volume", 0); } else S.ctl("volume", was); } }
        Bar { anchors.verticalCenter: parent.verticalCenter; width: root.tight ? 60 : 110; value: S.cur.volume ?? 0; property real last: 0; onMoved: v => { if (Date.now() - last > 50) { last = Date.now(); S.ctl("volume", v); } } onSettled: v => S.ctl("volume", v) }
        Item { width: 8; height: 1 }
        G { anchors.verticalCenter: parent.verticalCenter; icon: "picture_in_picture_alt"; size: 19; fill: false; hint: "Mini player"; onClicked: root.mini() }
        G { anchors.verticalCenter: parent.verticalCenter; icon: root.filled ? "close_fullscreen" : "open_in_full"; size: 18; hint: root.filled ? "Leave full screen" : "Full screen"; onClicked: root.full() } }
}
