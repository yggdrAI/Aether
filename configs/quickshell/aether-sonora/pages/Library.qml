import QtQuick
import qs.components
import qs.core
import qs.ui
// Your own files
Item {
    id: root
    property string words: ""
    property string genre: ""
    property var genres: []
    property var songs: []
    property var albums: []
    property var artists: []
    property var lists: []
    property int asked: 0
    readonly property string part: Nav.part
    readonly property var open: Nav.open
    readonly property string kind: open ? "open" : part
    onKindChanged: load(); onOpenChanged: load(); onWordsChanged: wait.restart(); onGenreChanged: load(); Component.onCompleted: { load(); field.words = words; }
    Connections { target: S; function onRevChanged() { root.load(); } }
    Timer { id: wait; interval: 140; onTriggered: root.load() }
    function load(): void {
        const n = ++asked, put = (k, r) => { if (n === asked && r.ok) root[k] = r.data; }, w = { words, genre };
        S.ask("genres", {}, r => genres = r.data ?? []);
        if (open) { S.ask("tracks", { kind: open.kind, key: String(open.key), sort: "artist" }, r => put("songs", r)); if (open.kind === "artist") S.ask("albums", { artist: open.key }, r => { if (n === asked && r.ok) root.albums = r.data; }); if (open.kind === "list") S.ask("lists", {}, r => { if (r.ok) root.lists = r.data; }); return; }
        if (part === "albums") S.ask("albums", Object.assign({ sort: S.conf.albumSort }, w), r => put("albums", r));
        else if (part === "artists") S.ask("artists", { words }, r => put("artists", r));
        else if (part === "lists") S.ask("lists", {}, r => put("lists", r));
        else S.ask("tracks", Object.assign({ kind: part === "songs" ? "all" : part, sort: part === "songs" ? S.conf.trackSort : "added" }, w), r => put("songs", r));
    }
    function shelf(ids: var, start: var, mix: var): void { S.ask("play", { ids, start, shuffle: mix }); }

    Void { visible: S.count.n === 0 && !S.scan.on; anchors.centerIn: parent; icon: "library_music"; title: "No music here yet"; sub: "Sonora plays the music files on this computer: MP3, FLAC, Opus, AAC, WAV and more. It looks in " + (S.conf.folders ?? []).map(f => f.replace(S.info.home ?? "?", "~")).join(", ") + " and notices by itself when you add something."
        Btn { text: "Add a folder"; icon: "create_new_folder"; strong: true; onClicked: S.ask("pick", { what: "folder" }, r => { if (r.data) S.set("folders", [...S.conf.folders.filter(f => f !== r.data), r.data]); }) } Btn { text: "Look again"; onClicked: S.ask("rescan") } }

    Item { visible: S.count.n > 0 || !!S.scan.on; anchors.fill: parent
        Item { id: head; visible: !root.open; width: parent.width; height: 48
            Pick { y: 4; options: [["albums", "Albums"], ["artists", "Artists"], ["songs", "Songs"], ["lists", "Playlists"], ["favs", "Favourites"], ["recent", "Recently played"]]; value: root.part; onPicked: v => Nav.part = v }
            Row { anchors { right: parent.right; rightMargin: 12 } spacing: 6
                T { visible: !!S.scan.on; height: 36; text: S.scan.total ? "Reading " + S.scan.done + " of " + S.scan.total : "Looking for music"; color: O.dim; rightPadding: 8 }
                G { visible: ["albums", "songs"].includes(root.part); icon: "swap_vert"; hint: "Sort"; onClicked: { const p = mapToItem(null, 0, 40), k = root.part === "albums" ? "albumSort" : "trackSort", o = root.part === "albums" ? [["artist", "Artist"], ["title", "Title"], ["year", "Newest first"], ["added", "Last added"]] : [["artist", "Artist"], ["title", "Title"], ["album", "Album"], ["year", "Newest first"], ["added", "Last added"], ["duration", "Longest first"], ["plays", "Most played"]]; Nav.menu = { x: p.x, y: p.y, items: o.map(x => [S.conf[k] === x[0] ? "check" : "", x[1], () => { S.set(k, x[0]); root.load(); }]) }; } }
                G { visible: ["albums", "songs", "favs"].includes(root.part) && root.genres.length > 0; icon: "filter_list"; on: root.genre !== ""; hint: root.genre || "Genre"; onClicked: { const p = mapToItem(null, 0, 40); Nav.menu = { x: p.x, y: p.y, items: [[root.genre ? "" : "check", "All genres", () => root.genre = ""], ...root.genres.map(g => [root.genre === g ? "check" : "", g, () => root.genre = g])] }; } }
                Field { id: field; visible: root.part !== "lists"; width: Math.min(260, root.width * 0.22); hint: "Search"; onWordsChanged: root.words = words; Connections { target: root; function onVisibleChanged() {} } } } }
        Item { id: opened; visible: !!root.open; width: parent.width; height: visible ? 176 : 0
            readonly property var sum: root.songs.reduce((s, t) => s + (t.duration ?? 0), 0)
            G { icon: "arrow_back"; hint: "Back"; onClicked: Nav.open = null }
            Art { x: 52; width: 160; height: 160; radius: root.open?.kind === "artist" ? 80 : 14; sign: root.open?.kind === "artist" ? "person" : root.open?.kind === "list" ? "queue_music" : "album"; source: S.url(root.open?.art ?? root.songs[0]?.art) }
            Column { x: 236; y: 14; width: parent.width - 260; spacing: 5
                T { width: parent.width; text: root.open?.title ?? ""; font { family: O.display; pixelSize: 34; weight: Font.Bold; letterSpacing: -0.6 } }
                T { width: parent.width; text: [root.open?.sub, root.open?.year, S.many(root.songs.length, "song"), S.long(opened.sum)].filter(x => x).join(", "); color: O.dim; font.pixelSize: 14; MouseArea { anchors.fill: parent; enabled: root.open?.kind === "album"; onClicked: Nav.artist(root.open.sub) } }
                Row { topPadding: 14; spacing: 10; Btn { text: "Play"; icon: "play_arrow"; strong: true; enabled: root.songs.length > 0; onClicked: root.shelf(root.songs.map(t => t.id), 0, false) } Btn { text: "Shuffle"; icon: "shuffle"; enabled: root.songs.length > 0; onClicked: root.shelf(root.songs.map(t => t.id), null, true) } Btn { icon: "queue_music"; text: "Queue"; enabled: root.songs.length > 0; onClicked: S.ask("add", { ids: root.songs.map(t => t.id) }, () => S.say("Added to the queue")) }
                    Btn { visible: root.open?.kind === "artist"; text: "About"; icon: "travel_explore"; onClicked: Nav.find(root.open.title, "artist") }
                    Btn { visible: root.open?.kind === "list"; text: "Rename"; onClicked: { nm.words = root.open.title; nm.visible = true; nm.input.forceActiveFocus(); } } Btn { visible: root.open?.kind === "list"; text: "Save as file"; onClicked: S.ask("pick", { what: "save", name: root.open.title }, r => { if (r.data) S.ask("export", { list: root.open.key, path: r.data }, x => { if (x.ok) S.say("Saved as " + x.data); }); }) }
                    Btn { id: del; property bool sure: false; visible: root.open?.kind === "list"; text: sure ? "Really delete?" : "Delete"; onClicked: { if (!sure) { sure = true; calm.start(); return; } S.ask("listDrop", { list: root.open.key }); Nav.open = null; sure = false; } Timer { id: calm; interval: 3000; onTriggered: del.sure = false } } }
                Field { id: nm; visible: false; icon: "edit"; hint: "New name"; onEntered: { S.ask("listName", { list: root.open.key, name: words }); Nav.open = Object.assign({}, root.open, { title: words }); visible = false; } } } }
        Loader { id: body; y: root.open ? 192 : 56; width: parent.width; height: parent.height - y; sourceComponent: root.open ? (root.open.kind === "artist" ? pArtist : pSongs) : ({ albums: pAlbums, artists: pArtists, lists: pLists })[root.part] ?? pSongs; onLoaded: fade.restart(); NumberAnimation { id: fade; target: body; property: "opacity"; from: 0; to: 1; duration: Theme.ms(200) } }
    }
    component Tile: Item { id: tl; property string title; property string sub; property string pic; property string sign: "album"; property bool round: false; property bool plays: true; property real size: 180; signal opened(); signal played(); width: size; height: size + 50
        Item { width: tl.size; height: tl.size; scale: tm.containsMouse || pm.containsMouse ? 1.025 : 1; Behavior on scale { NumberAnimation { duration: Theme.ms(220); easing.type: Easing.OutCubic } }
            Art { anchors.fill: parent; radius: tl.round ? width / 2 : 14; soft: false; sign: tl.sign; source: S.url(tl.pic) }
            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: tl.opened() }
            Rectangle { visible: tl.plays; anchors { right: parent.right; bottom: parent.bottom; margins: 12 } width: 44; height: 44; radius: 22; color: O.ink; opacity: tm.containsMouse || pm.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } } Icon { anchors.centerIn: parent; name: "play_arrow"; size: 26; fill: 1; color: O.dark } MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: tl.played() } } }
        T { y: tl.size + 9; width: tl.size; text: tl.title; horizontalAlignment: tl.round ? Text.AlignHCenter : Text.AlignLeft; font.weight: Font.DemiBold } T { y: tl.size + 28; width: tl.size; text: tl.sub; horizontalAlignment: tl.round ? Text.AlignHCenter : Text.AlignLeft; color: O.dim; font.pixelSize: 12 } }
    component Shelf: GridView { id: gv; property int cols: Math.max(2, Math.floor(width / 204)); cellWidth: Math.floor((width - 12) / cols); cellHeight: cellWidth - 22 + 66; clip: true; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 600; keyNavigationEnabled: false; Rectangle { parent: gv; anchors.right: parent.right; width: 3; radius: 2; color: O.ink_(0.2); visible: gv.contentHeight > gv.height + 1; y: gv.visibleArea.yPosition * gv.height; height: Math.max(24, gv.visibleArea.heightRatio * gv.height) } }
    function start(kind: string, key: string): void { S.ask("tracks", { kind, key }, r => { if (r.ok) shelf(r.data.map(t => t.id), 0, null); }); }
    Component { id: pAlbums; Shelf { model: root.albums.length; T { visible: !root.albums.length && root.words !== ""; text: "No album matches"; color: O.dim } delegate: Tile { required property int index; readonly property var a: root.albums[index] ?? S.none; size: GridView.view.cellWidth - 22; title: a.title ?? ""; sub: (a.artist ?? "") + (a.year ? ", " + a.year : ""); pic: a.art ?? ""; onOpened: Nav.album(a); onPlayed: root.start("album", a.key) } } }
    Component { id: pArtists; Shelf { model: root.artists.length; delegate: Tile { required property int index; readonly property var a: root.artists[index] ?? S.none; size: GridView.view.cellWidth - 22; round: true; sign: "person"; title: a.name ?? ""; sub: S.many(a.albums ?? 0, "album") + ", " + S.many(a.n ?? 0, "song"); pic: a.art ?? ""; onOpened: Nav.artist(a.name); onPlayed: root.start("artist", a.name) } } }
    Component { id: pLists; Item { Row { id: tools; spacing: 10; Field { id: made; icon: "playlist_add"; hint: "New playlist"; onEntered: { if (words.trim()) S.ask("listMake", { name: words }); words = ""; } } Btn { text: "Load a playlist file"; onClicked: S.ask("pick", { what: "playlist" }, r => { if (r.data) S.ask("import", { path: r.data }); }) } }
        Shelf { y: 54; width: parent.width; height: parent.height - 54; model: root.lists.length; delegate: Tile { required property int index; readonly property var a: root.lists[index] ?? S.none; size: GridView.view.cellWidth - 22; sign: "queue_music"; title: a.name ?? ""; sub: S.many(a.n ?? 0, "song"); pic: a.art ?? ""; plays: (a.n ?? 0) > 0; onOpened: Nav.open = { kind: "list", key: a.id, title: a.name, art: a.art }; onPlayed: root.start("list", String(a.id)) } } } }
    Component { id: pSongs; Item { Songs { anchors.fill: parent; songs: root.songs; numbers: root.open?.kind === "album"; list: root.open?.kind === "list" ? root.open.key : 0 } T { visible: !root.songs.length && !S.scan.on; text: root.words ? "No song matches" : root.part === "favs" && !root.open ? "Press the heart of a song to keep it here" : root.part === "recent" && !root.open ? "What you listen to will be here" : root.open?.kind === "list" ? "Add songs with the ⋯ button of any song" : ""; color: O.dim } } }
    Component { id: pArtist; Songs { songs: root.songs; header: Item { width: ListView.view.width; height: root.albums.length ? 232 : 0; ListView { width: parent.width; height: 220; orientation: ListView.Horizontal; spacing: 18; clip: true; model: root.albums.length; delegate: Tile { required property int index; readonly property var a: root.albums[index] ?? S.none; size: 150; title: a.title ?? ""; sub: String(a.year ?? S.many(a.n ?? 0, "song")); pic: a.art ?? ""; onOpened: Nav.album(a); onPlayed: root.start("album", a.key) } } } } }
}
