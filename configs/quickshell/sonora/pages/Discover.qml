import QtQuick
import qs.components
import qs.core
import qs.ui
// Artists, albums and credits from MusicBrainz, similar artists from ListenBrainz
Item {
    id: root
    property string kind: "artist"
    property var hits: null
    property bool busy: false
    property var thing: null        // { kind, ... }
    property var like: null
    property var trail: []
    property int asked: 0
    Component.onCompleted: take()
    Connections { target: Nav; function onLookupChanged() { root.take(); } }
    function take(): void { if (!Nav.lookup) return; kind = Nav.lookup.kind; f.words = Nav.lookup.words; Nav.lookup = null; find(true); }
    function find(first: bool): void { if (!f.words.trim()) return; const n = ++asked; busy = true; thing = null; trail = []; S.ask("find", { words: f.words, kind }, r => { if (n !== asked) return; busy = false; hits = r.ok ? r.data : []; if (first && hits.length) show(hits[0], true); }); }
    function show(h: var, fresh: bool): void { const n = ++asked; busy = true; if (thing && !fresh) trail = [...trail, thing]; like = null; S.ask({ artist: "artist", album: "album", track: "credits" }[h.kind], { id: h.id }, r => { if (n !== asked) return; busy = false; if (!r.ok) return; thing = Object.assign({ kind: h.kind, year: h.year }, r.data); more(); }); }
    function more(): void { const n = asked; if (thing?.kind === "artist") S.ask("similar", { id: thing.id }, r => { if (n === asked) like = r.ok ? r.data : []; }); }
    Row { spacing: 22; Field { id: f; width: 360; hint: "Search the open music databases"; onEntered: root.find(false) } Pick { y: 3; options: [["artist", "Artists"], ["album", "Albums"], ["track", "Songs"]]; value: root.kind; onPicked: v => { root.kind = v; root.find(false); } } T { visible: root.busy; height: 36; text: "Looking"; color: O.dim } }
    Void { visible: !root.hits && !root.busy && !root.thing; anchors.centerIn: parent; icon: "travel_explore"; title: "Find out about music"; sub: "Artists and their albums, who wrote and produced a song, and who sounds alike. From MusicBrainz and ListenBrainz, which anyone can edit. Only the words you search for are sent." }
    T { visible: root.hits?.length === 0 && !root.busy; y: 60; text: "Nothing found"; color: O.dim }
    ListView { id: hl; y: 56; width: root.thing ? Math.min(300, root.width * 0.28) : Math.min(720, root.width); height: parent.height - y; clip: true; boundsBehavior: Flickable.StopAtBounds; model: root.hits?.length ?? 0
        delegate: Rectangle { id: h; required property int index; readonly property var i: root.hits[index] ?? S.none; width: hl.width - 8; height: 54; radius: 12; color: O.ink_(root.thing?.id === i.id ? 0.1 : hm.containsMouse ? 0.055 : 0); Column { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28; spacing: 2; T { width: parent.width; text: h.i.title ?? ""; font.pixelSize: 14 } T { visible: text; width: parent.width; text: [h.i.sub, h.i.album, h.i.year].filter(x => x).join(", "); color: O.dim; font.pixelSize: 12 } } MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; onClicked: root.show(h.i, true) } } }
    Page { visible: !!root.thing; x: hl.width + 24; y: 56; width: parent.width - x; height: parent.height - y
        Row { spacing: 10; G { visible: root.trail.length > 0; icon: "arrow_back"; onClicked: { ++root.asked; root.thing = root.trail[root.trail.length - 1]; root.trail = root.trail.slice(0, -1); root.like = null; root.more(); } } T { width: Math.min(implicitWidth, root.width - hl.width - 100); text: root.thing?.name ?? root.thing?.title ?? ""; font { family: O.display; pixelSize: 36; weight: Font.Bold; letterSpacing: -0.7 } } }
        T { visible: text; width: parent.width; wrapMode: Text.Wrap; color: O.dim; font.pixelSize: 14; text: { const t = root.thing; return !t ? "" : t.kind === "artist" ? [t.about.replace(/ · /g, ", "), t.genres.join(", ")].filter(x => x).join("\n") : t.kind === "album" ? [t.artist, t.date, t.label, t.country].filter(x => x).join(", ") : [t.artist, t.date].filter(x => x).join(", "); } }
        Flow { width: parent.width; spacing: 8; Repeater { model: root.thing?.links ?? []; Btn { required property var modelData; text: modelData.name; icon: "open_in_new"; onClicked: S.ask("open", { url: modelData.url }) } } Repeater { model: [["youtube", "YouTube Music"], ["apple", "Apple Music"], ["bandcamp", "Bandcamp"], ["spotify", "Spotify"]]; Btn { required property var modelData; text: modelData[1]; icon: "search"; onClicked: S.ask("open", { site: modelData[0], words: root.thing.kind === "artist" ? root.thing.name : root.thing.title + " " + root.thing.artist }) } } }
        T { visible: !!root.like?.length; topPadding: 6; text: "Similar artists"; font { pixelSize: 16; weight: Font.DemiBold } }
        Flow { visible: !!root.like?.length; width: parent.width; spacing: 8; Repeater { model: root.like ?? []; Btn { required property var modelData; text: modelData.title; onClicked: root.show(modelData, false) } } }
        T { visible: !!root.thing?.albums?.length; topPadding: 6; text: "Albums"; font { pixelSize: 16; weight: Font.DemiBold } }
        Flow { visible: !!root.thing?.albums; width: parent.width; spacing: 16; Repeater { model: root.thing?.albums ?? []; Item { id: al; required property var modelData; width: 132; height: 176; Art { width: 132; height: 132; radius: 12; soft: false; sign: "album"; source: al.modelData.art; scale: am.containsMouse ? 1.03 : 1; Behavior on scale { NumberAnimation { duration: Theme.ms(180) } } } T { y: 138; width: 132; text: al.modelData.title; font.pixelSize: 12 } T { y: 155; width: 132; text: al.modelData.year; color: O.faint; font.pixelSize: 11 } MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: root.show(al.modelData, false) } } } }
        Column { width: parent.width; Repeater { model: root.thing?.tracks ?? []; Rectangle { id: tr; required property var modelData; width: parent.width; height: 38; radius: 10; color: O.ink_(tm.containsMouse ? 0.055 : 0); T { x: 10; width: 34; height: 38; text: tr.modelData.n; color: O.faint } T { x: 50; width: parent.width - 130; height: 38; text: tr.modelData.title } T { anchors { right: parent.right; rightMargin: 12 } height: 38; text: tr.modelData.secs ? S.time(tr.modelData.secs) : ""; color: O.dim } MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: root.show({ kind: "track", id: tr.modelData.id }, false) } } } }
        Column { width: parent.width; Repeater { model: root.thing?.credits ?? []; Item { required property var modelData; width: parent.width; height: Math.max(34, nm.height + 12); T { width: 190; height: 34; text: modelData.role; color: O.faint } T { id: nm; x: 200; y: 8; width: parent.width - 200; wrapMode: Text.Wrap; text: modelData.names } } } T { visible: root.thing?.credits?.length === 0; text: "Nobody has entered credits for this recording yet"; color: O.dim } }
    }
}
