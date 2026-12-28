import QtQuick
import qs.components
import qs.core
// Songs of an album, a playlist or the whole library
ListView {
    id: root
    property var songs: []
    property bool numbers: false        // album: its own numbers instead of small covers
    property bool wide: width > 720
    property int list: 0                // playlist the songs belong to: can be sorted and taken out
    model: songs.length; clip: true; boundsBehavior: Flickable.StopAtBounds; reuseItems: true; cacheBuffer: 400
    function menu(t: var, item: var, x: real, y: real): void {
        const p = item.mapToItem(null, x, y), l = [["play_arrow", "Play next", () => S.ask("add", { ids: [t.id], next: true })], ["queue_music", "Add to the end of the queue", () => S.ask("add", { ids: [t.id] })], ["favorite", t.fav ? "Remove from favourites" : "Add to favourites", () => S.ask("fav", { id: t.id, on: !t.fav })], null, ["album", "Go to the album", () => Nav.album(t)], ["person", "Go to the artist", () => Nav.artist(t.albumartist)], ["travel_explore", "Look up credits", () => Nav.find(t.title + " " + t.artist, "track")], ["folder_open", "Show the file", () => S.ask("reveal", { id: t.id })]];
        if (list) l.push(null, ["remove", "Remove from this playlist", () => S.ask("listRemove", { item: t.item })]);
        S.ask("lists", {}, r => { Nav.menu = { x: p.x, y: p.y, items: [...l, null, ["playlist_add", "New playlist with this", () => S.ask("listMake", { name: t.title, ids: [t.id] }, x => { if (x.ok) S.say("Playlist “" + t.title + "” made. Rename it in Library, Playlists."); })], ...(r.data ?? []).slice(0, 8).map(x => ["playlist_add", "Add to " + x.name, () => S.ask("listAdd", { list: x.id, ids: [t.id] }, () => S.say("Added to " + x.name))])] }; });
    }
    delegate: Item {
        id: d
        required property int index
        readonly property var t: root.songs[index] ?? S.none
        readonly property bool now: !S.spot && S.track?.id === t.id
        width: root.width; height: 54
        Rectangle { anchors { fill: parent; rightMargin: 12 } radius: 12; color: O.ink_(d.now ? 0.1 : m.containsMouse || g.containsMouse ? 0.055 : 0); Behavior on color { ColorAnimation { duration: Theme.ms(120) } } }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onDoubleClicked: S.ask("play", { ids: root.songs.map(s => s.id), start: d.index }); onClicked: e => { if (e.button === Qt.RightButton) root.menu(d.t, d, e.x, e.y); } }
        Item { x: 8; y: 7; width: 40; height: 40
            Art { visible: !root.numbers; anchors.fill: parent; radius: 6; soft: false; source: S.small(d.t.art) }
            T { visible: root.numbers && !hot.visible; anchors.centerIn: parent; text: d.t.track ?? "–"; color: d.now ? O.ink : O.faint }
            Rectangle { id: hot; visible: m.containsMouse || g.containsMouse || d.now; anchors.fill: parent; radius: 6; color: root.numbers ? "transparent" : "#90000000"; Icon { anchors.centerIn: parent; name: d.now && S.playing && !g.containsMouse ? "graphic_eq" : d.now && S.playing ? "pause" : "play_arrow"; size: 22; fill: 1; color: O.ink } MouseArea { id: g; anchors.fill: parent; hoverEnabled: true; onClicked: d.now ? S.ctl("toggle") : S.ask("play", { ids: root.songs.map(s => s.id), start: d.index }) } } }
        Column { x: 62; anchors.verticalCenter: parent.verticalCenter; width: (root.wide ? root.width * 0.46 : root.width - 220) - 62; spacing: 2; T { width: parent.width; text: d.t.title ?? ""; font { pixelSize: 14; weight: d.now ? Font.Bold : Font.Medium } } T { width: parent.width; text: d.t.artist ?? ""; color: O.dim; font.pixelSize: 12 } }
        T { visible: root.wide && !root.numbers; x: root.width * 0.48; width: root.width * 0.28; height: parent.height; text: d.t.album ?? ""; color: O.dim }
        T { visible: root.wide && root.numbers; x: root.width * 0.48; width: root.width * 0.28; height: parent.height; text: S.grade(d.t); color: O.faint; font.pixelSize: 12 }
        Row { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
            G { visible: root.list > 0; opacity: m.containsMouse ? 1 : 0.001; icon: "keyboard_arrow_up"; size: 16; onClicked: S.ask("listMove", { list: root.list, item: d.t.item, to: d.index - 1 }) } G { visible: root.list > 0; opacity: m.containsMouse ? 1 : 0.001; icon: "keyboard_arrow_down"; size: 16; onClicked: S.ask("listMove", { list: root.list, item: d.t.item, to: d.index + 1 }) }
            G { icon: "favorite"; size: 17; fill: d.t.fav ?? false; on: false; opacity: d.t.fav || m.containsMouse ? 1 : 0.25; onClicked: S.ask("fav", { id: d.t.id, on: !d.t.fav }) }
            T { width: 46; height: 33; text: S.time(d.t.duration); color: O.dim; horizontalAlignment: Text.AlignRight }
            G { icon: "more_horiz"; size: 17; onClicked: root.menu(d.t, this, 0, 34) } }
    }
    Rectangle { anchors.right: parent.right; width: 3; radius: 2; color: O.ink_(0.2); visible: root.contentHeight > root.height + 1; y: root.visibleArea.yPosition * root.height; height: Math.max(24, root.visibleArea.heightRatio * root.height) }
}
