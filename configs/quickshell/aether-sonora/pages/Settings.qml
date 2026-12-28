import QtQuick
import qs.components
import qs.core
import qs.ui
Page {
    id: root
    spacing: 4
    component Head: T { width: parent.width; height: 54; verticalAlignment: Text.AlignBottom; bottomPadding: 8; font { family: O.display; pixelSize: 20; weight: Font.DemiBold } }
    component Set: Sw { property string key: ""; width: Math.min(parent.width, 780); on: S.conf[key] ?? false; onFlipped: v => S.set(key, v) }
    Head { text: "Music folders"; height: 34 }
    Repeater { model: S.conf.folders ?? []; Item { required property string modelData; width: Math.min(parent.width, 780); height: 42; Icon { height: 42; name: "folder"; fill: 1; size: 19; color: O.dim } T { x: 32; width: parent.width - 80; height: 42; text: modelData.replace(S.info.home ?? "?", "~"); elide: Text.ElideMiddle } G { anchors { right: parent.right; verticalCenter: parent.verticalCenter } icon: "close"; size: 17; hint: "Take off the list. The files stay, their favourites and plays are forgotten"; onClicked: S.set("folders", S.conf.folders.filter(f => f !== modelData)) } Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: O.line } } }
    Row { topPadding: 12; spacing: 10; Btn { text: "Add a folder"; icon: "create_new_folder"; onClicked: S.ask("pick", { what: "folder" }, r => { if (r.data) S.set("folders", [...S.conf.folders.filter(f => f !== r.data), r.data]); }) } Btn { text: "Look for changes now"; onClicked: S.ask("rescan") } T { height: 36; leftPadding: 8; color: O.dim; text: S.scan.on ? "Reading " + (S.scan.done ?? 0) + " of " + (S.scan.total ?? 0) : S.many(S.count.n ?? 0, "song") + ", " + S.many(S.count.albums ?? 0, "album") + ", " + S.long(S.count.secs) } }
    Head { text: "On the desktop" }
    Set { key: "bar"; title: "Small player in the status bar"; sub: "Shows the song of any player. Click for the mini player, right-click to pause, scroll to skip" }
    Set { key: "notify"; title: "Notification for a new song"; sub: "For your own files, when this window is not open. Spotify has its own setting for this" }
    Set { key: "tray"; title: "Icon in the tray"; sub: "While something from your library is loaded" }
    Set { key: "lock"; title: "Song on the lock screen"; sub: "Title and artist only, nothing can be pressed there" }
    Head { text: "Mini player" }
    Set { key: "miniTop"; title: "Always on top"; sub: "Stays above other windows and on every workspace" }
    Set { key: "miniClear"; title: "Clear background" }
    Head { text: "Privacy" }
    Set { key: "history"; title: "Remember what I play"; sub: "Counts plays of your own files, on this computer only. Nothing is recorded about Spotify" }
    Set { key: "lyricsOnline"; title: "Look up missing lyrics in LRCLIB"; sub: "Sends title, artist, album and length of the song. LRCLIB is an open database filled by its users; who holds the rights to a text is not stated there. Not used for Spotify, whose rules forbid it" }
    Set { key: "discover"; title: "Look up artists online"; sub: "Discover sends your search words to MusicBrainz and ListenBrainz" }
    Row { topPadding: 12; spacing: 10; Btn { id: fg; property bool sure: false; text: sure ? "Really forget all plays?" : "Forget what I played"; onClicked: { if (!sure) { sure = true; return; } S.ask("forgetPlays", {}, () => S.say("Forgotten")); sure = false; } } Btn { visible: !!S.account.signedIn; text: "Sign out of Spotify"; onClicked: S.ask("spotifySignOut") } }
    T { topPadding: 14; width: Math.min(parent.width, 780); wrapMode: Text.Wrap; lineHeight: 1.3; color: O.faint; font.pixelSize: 12; text: "Keys: Space plays and pauses, ← → jump 5 seconds, Ctrl with ← → skips, Ctrl+1 to 6 change the page, Ctrl+F searches, F fills the screen, M opens the mini player, Esc closes." }
}
