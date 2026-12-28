import QtQuick
import Quickshell
import qs.components
import qs.core
import qs.ui
// The Spotify app, and with your own sign-in what its Web API gives: playlists, saved music, search, devices
Item {
    id: root
    property string part: "playlists"
    property var items: null
    property var open: null
    property int asked: 0
    readonly property bool inside: S.account.signedIn ?? false
    onPartChanged: { open = null; load(); } onInsideChanged: load(); Component.onCompleted: load()
    function get(what: string, value: var): void { const n = ++asked; items = null; S.ask("spotify", { what, value }, r => { if (n === root.asked) root.items = r.ok ? r.data : []; }); }
    function load(): void { if (!inside) return; if (part === "search") { items = []; if (find.words) get("search", find.words); } else get(part); }
    function enter(i: var): void { if (["playlist", "album", "artist"].includes(i.kind)) { open = i; get(i.kind, i.id); } else start(i); }
    function start(i: var): void { // a song keeps its place in the playlist or album it was chosen from
        const c = open && open.kind !== "artist" ? open.uri : "";
        if (c && i.kind === "track") S.ask("spotify", { what: "play", value: { context: c, uri: i.uri } }); else S.ask("control", { who: "spotify", what: "open", value: i.uri });
    }
    Page { anchors.fill: parent; visible: !root.inside
        T { text: "Spotify"; font { family: O.display; pixelSize: 34; weight: Font.Bold } }
        T { width: Math.min(parent.width, 720); wrapMode: Text.Wrap; lineHeight: 1.3; color: O.dim; font.pixelSize: 14; text: S.sp.there ? "The Spotify app is running. All its controls work here and in the mini player: play, skip, seek, volume, shuffle and repeat. That needs no sign-in." : "Start the Spotify app and it can be controlled from here, without any sign-in." }
        Row { spacing: 10; Btn { visible: !S.sp.there; text: "Start Spotify"; strong: true; onClicked: S.ask("startSpotify") } Btn { visible: !!S.sp.there; text: "Show Spotify"; onClicked: S.ask("control", { who: "spotify", what: "raise" }) } Field { id: link; enabled: !!S.sp.there; opacity: enabled ? 1 : 0.4; width: 340; icon: "link"; hint: "Paste a Spotify link to play it"; onEntered: { S.ask("control", { who: "spotify", what: "open", value: words }); words = ""; } } }
        Item { width: 1; height: 10 }
        T { text: "Playlists, saved music and devices"; font { family: O.display; pixelSize: 22; weight: Font.DemiBold } }
        T { width: Math.min(parent.width, 720); wrapMode: Text.Wrap; lineHeight: 1.3; color: O.dim; text: "For these, Spotify wants every developer to use an ID of their own. It is free with Spotify Premium and takes a few minutes. The sign-in happens in your browser; Sonora never sees your password, and keeps the permission encrypted on this computer." }
        component Step: Item { property int no: 1; property string what: ""; default property alias extra: ex.data; width: Math.min(parent.width, 720); height: Math.max(44, sc.height + 12); Rectangle { width: 28; height: 28; radius: 14; color: O.ink_(0.1); T { anchors.centerIn: parent; text: no; font.weight: Font.Bold } } Column { id: sc; x: 44; width: parent.width - 44; spacing: 10; T { width: parent.width; topPadding: 5; wrapMode: Text.Wrap; lineHeight: 1.25; text: what } Row { id: ex; spacing: 10 } } }
        Step { no: 1; what: "Open Spotify's developer page, sign in and create an app. Any name will do. Tick “Web API”."; Btn { text: "Open the page"; icon: "open_in_new"; onClicked: S.ask("open", { url: "https://developer.spotify.com/dashboard" }) } }
        Step { no: 2; what: "As redirect URI enter exactly " + (S.account.redirect ?? ""); Btn { text: "Copy it"; icon: "content_copy"; onClicked: { Quickshell.clipboardText = S.account.redirect; S.say("Copied"); } } }
        Step { no: 3; what: "Copy the app's client ID here. The secret is not needed; keep it to yourself."; Field { id: cid; icon: "key"; width: 330; hint: "Client ID"; words: S.conf.spotifyClient ?? "" } Btn { visible: !S.account.busy; strong: true; enabled: /^[0-9a-f]{32}$/.test(cid.words.trim()); text: "Sign in"; onClicked: { S.set("spotifyClient", cid.words.trim()); S.ask("spotifySignIn", {}, () => {}); } } Btn { visible: !!S.account.busy; text: "Waiting for your browser. Cancel"; onClicked: S.ask("spotifyCancel") } }
        T { visible: !!S.account.note; width: Math.min(parent.width, 720); wrapMode: Text.Wrap; text: S.account.note ?? "" }
    }
    Item { anchors.fill: parent; visible: root.inside
        Item { width: parent.width; height: 48
            Pick { y: 4; options: [["playlists", "Playlists"], ["saved", "Saved songs"], ["albums", "Albums"], ["recent", "Recently played"], ["search", "Search"], ["devices", "Devices"]]; value: root.part; onPicked: v => root.part = v }
            Row { anchors { right: parent.right; rightMargin: 12 } spacing: 10; T { height: 36; text: (S.account.name || "Signed in") + (S.account.premium === false ? ", without Premium" : ""); color: O.dim } Btn { text: "Sign out"; onClicked: S.ask("spotifySignOut") } } }
        Field { id: find; visible: root.part === "search" && !root.open; y: 54; width: 380; hint: "Songs, artists, albums, playlists"; onEntered: root.load(); onVisibleChanged: if (visible) input.forceActiveFocus() }
        Row { visible: !!root.open; y: 54; spacing: 12; G { icon: "arrow_back"; onClicked: { root.open = null; root.load(); } } T { height: 38; text: root.open?.title ?? ""; font { family: O.display; pixelSize: 24; weight: Font.Bold } } Btn { visible: root.open?.kind !== "artist"; text: "Play"; icon: "play_arrow"; strong: true; onClicked: S.ask("control", { who: "spotify", what: "open", value: root.open.uri }) } Btn { text: "Open in Spotify"; icon: "open_in_new"; onClicked: S.ask("open", { url: root.open.link }) } }
        T { visible: root.items === null || root.items.length === 0 && !(root.part === "search" && !find.words); y: 112; text: root.items === null ? "Asking Spotify" : "Nothing here"; color: O.dim }
        ListView { id: lv; y: root.open || root.part === "search" ? 108 : 58; width: parent.width; height: parent.height - y - 20; clip: true; boundsBehavior: Flickable.StopAtBounds; keyNavigationEnabled: false; model: root.items?.length ?? 0
            delegate: Item { id: d; required property int index; readonly property var i: root.items?.[index] ?? S.none; readonly property bool dev: root.part === "devices"; readonly property bool now: S.spot && !!i.uri && S.track?.uri === i.uri; width: lv.width - 12; height: 58
                Rectangle { anchors.fill: parent; radius: 12; color: O.ink_(d.now ? 0.1 : dm.containsMouse ? 0.055 : 0) }
                Art { visible: !d.dev; x: 8; y: 7; width: 44; height: 44; radius: 4; soft: false; source: d.i.art ?? ""; sign: d.i.kind === "artist" ? "person" : "music_note" } Icon { visible: d.dev; x: 18; height: 58; size: 24; name: d.i.kind === "Smartphone" ? "smartphone" : d.i.kind === "Speaker" ? "speaker" : "computer" }
                Column { x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 280; spacing: 2; T { width: parent.width; text: (d.dev ? d.i.name : d.i.title) ?? ""; font.pixelSize: 14 } T { width: parent.width; text: d.dev ? d.i.on ? "Playing here" : d.i.fixed ? "Cannot be controlled" : "" : [d.i.sub, d.i.album].filter(x => x).join(", "); visible: text; color: O.dim; font.pixelSize: 12 } }
                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: { if (d.dev) S.ask("spotify", { what: "transfer", value: d.i.id }, r => { if (r.ok) root.load(); }); else if (d.i.kind !== "track") root.enter(d.i); } onDoubleClicked: if (d.i.kind === "track") root.start(d.i) }
                Row { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } G { visible: d.i.kind === "track"; opacity: dm.containsMouse ? 1 : 0.3; icon: "play_arrow"; hint: "Play"; onClicked: root.start(d.i) } G { visible: d.i.kind === "track"; opacity: dm.containsMouse ? 1 : 0.001; icon: "queue_music"; hint: "Add to Spotify's queue"; size: 18; onClicked: S.ask("spotify", { what: "queue", value: d.i.uri }, r => { if (r.ok) S.say("Added to Spotify's queue"); }) } T { height: 38; width: 76; horizontalAlignment: Text.AlignRight; color: O.dim; text: d.dev ? (d.i.volume !== null && d.i.volume !== undefined ? d.i.volume + "%" : "") : d.i.duration ? S.time(d.i.duration) : d.i.n ? S.many(d.i.n, "song") : "" } } } }
        T { anchors.bottom: parent.bottom; text: "Content from Spotify"; color: O.faint; font.pixelSize: 11 }
    }
}
