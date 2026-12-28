import QtQuick
import qs.components
import qs.core
import qs.ui
// What is playing, as large as it deserves
Item {
    id: root
    property bool full: false
    property string side: "queue"
    property var queue: []
    property var words: null
    property var facts: null
    readonly property int id: S.spot ? -1 : S.track?.id ?? -1
    onIdChanged: { words = null; facts = null; load(); }
    onSideChanged: load()
    Component.onCompleted: load()
    function load(): void {
        if (S.spot) return; const i = id;
        S.ask("queue", {}, r => { if (r.ok) queue = r.data; });
        if (i >= 0 && side === "lyrics" && !words) S.ask("lyrics", { id: i }, r => { if (root.id === i) root.words = r.ok ? r.data : S.none; });
        if (i >= 0 && !facts) S.ask("track", { id: i }, r => { if (root.id === i) root.facts = r.data; });
    }
    Connections { target: S; function onStChanged() { again.restart(); } }
    Timer { id: again; interval: 60; onTriggered: if (!S.spot) S.ask("queue", {}, r => { if (r.ok && JSON.stringify(r.data) !== JSON.stringify(root.queue)) root.queue = r.data; }) }
    Binding { target: S; property: "fine"; value: root.side === "lyrics" && !S.spot }

    Void { visible: !S.track; anchors.centerIn: parent; icon: "graphic_eq"; title: "Nothing playing"; sub: S.count.n ? "Choose something from your library, or start Spotify." : "Add a folder with music to your library, or start Spotify."
        Btn { text: "Library"; strong: true; onClicked: Nav.page = "library" } Btn { text: "Spotify"; onClicked: Nav.page = "spotify" } }

    Item { id: stage; visible: !!S.track; anchors.fill: parent
        readonly property bool narrow: width < 860
        readonly property real big: Math.min(height * (root.full ? 0.7 : 0.86), width * (narrow ? 0.4 : 0.42), 640)
        Art { id: art; width: stage.big; height: width; x: 8; y: (parent.height - height) / 2; radius: S.spot ? 8 : 20; source: S.url(S.cover)
            scale: S.playing || S.spot ? 1 : 0.965; Behavior on scale { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutCubic } } }
        Item { id: text; x: art.x + art.width + 48; width: parent.width - x - 8; y: art.y; height: art.height
            Column { id: heads; width: parent.width; spacing: 6
                T { id: ti; width: parent.width; text: S.track?.title ?? ""; wrapMode: Text.Wrap; maximumLineCount: 3; font { family: O.display; weight: Font.Bold; letterSpacing: -1.2; pixelSize: (root.full ? 1.25 : 1) * (text.length > 44 ? 34 : text.length > 24 ? 44 : 58) * (stage.narrow ? 0.62 : 1) } lineHeight: 1.02; bottomPadding: 6 }
                T { width: Math.min(implicitWidth, parent.width); text: S.track?.artist ?? ""; font { pixelSize: 21; weight: Font.DemiBold } MouseArea { anchors.fill: parent; enabled: !S.spot; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: Nav.artist(S.track.albumartist) } }
                T { width: Math.min(implicitWidth, parent.width); text: (S.track?.album ?? "") + (S.track?.year ? ", " + S.track.year : ""); color: O.dim; font.pixelSize: 15; MouseArea { anchors.fill: parent; enabled: !S.spot; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: Nav.album(S.track) } }
                T { visible: !S.spot; width: parent.width; text: S.grade(S.track); color: O.faint; font.pixelSize: 12 }
                Row { visible: S.spot; spacing: 10; topPadding: 8; T { height: 36; text: "Playing in Spotify"; color: O.dim } Btn { text: "Open in Spotify"; icon: "open_in_new"; onClicked: S.track?.link ? S.ask("open", { url: S.track.link }) : S.ctl("raise") } }
            }
            Item { visible: !S.spot && !stage.narrow || !S.spot && stage.height > 420; y: heads.height + 22; width: parent.width; height: parent.height - y
                Pick { options: [["queue", "Up next"], ["lyrics", "Lyrics"], ["facts", "Details"]]; value: root.side; onPicked: v => root.side = v }
                G { anchors { right: parent.right } visible: root.side === "queue" && root.queue.length > 1; icon: "clear_all"; size: 18; hint: "Clear the queue"; onClicked: S.ask("clear") }
                Loader { y: 42; width: parent.width; height: parent.height - 42; sourceComponent: ({ queue: pQueue, lyrics: pWords, facts: pFacts })[root.side] }
            }
        }
    }
    Component { id: pQueue; ListView { clip: true; boundsBehavior: Flickable.StopAtBounds; readonly property var next: root.queue.filter(t => t.at > (S.own.at ?? 0)); model: next.length; T { visible: !parent.next.length; text: "Nothing after this one"; color: O.faint; height: 34 }
        delegate: Item { id: q; required property int index; readonly property var t: ListView.view.next[index] ?? S.none; width: ListView.view.width; height: 48
            Rectangle { anchors.fill: parent; radius: 11; color: O.ink_(qm.containsMouse ? 0.06 : 0) }
            Art { x: 6; y: 6; width: 36; height: 36; radius: 6; soft: false; source: S.small(q.t.art) } Column { x: 54; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 190; T { width: parent.width; text: q.t.title ?? ""; } T { width: parent.width; text: q.t.artist ?? ""; color: O.dim; font.pixelSize: 11 } }
            MouseArea { id: qm; anchors.fill: parent; hoverEnabled: true; onClicked: S.ask("jump", { at: q.t.at }) }
            Row { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } G { opacity: qm.containsMouse ? 1 : 0.001; icon: "keyboard_arrow_up"; size: 15; enabled: q.index > 0; onClicked: S.ask("move", { from: q.t.at, to: q.t.at - 1 }) } G { opacity: qm.containsMouse ? 1 : 0.001; icon: "close"; size: 15; onClicked: S.ask("drop", { at: q.t.at }) } T { height: 31; width: 40; horizontalAlignment: Text.AlignRight; text: S.time(q.t.duration); color: O.faint; font.pixelSize: 12 } } } } }
    Component { id: pWords; Item { id: pw
        readonly property var lines: root.words?.lines ?? null
        readonly property int line: { if (!lines) return -1; let k = -1; for (let i = 0; i < lines.length && lines[i][0] <= S.pos + 0.15; i++) k = i; return k; }
        ListView { id: wl; anchors.fill: parent; visible: !!pw.lines; clip: true; model: pw.lines?.length ?? 0; spacing: 10; currentIndex: pw.line; keyNavigationEnabled: false; highlightRangeMode: ListView.ApplyRange; preferredHighlightBegin: height * 0.34; preferredHighlightEnd: height * 0.42; highlightMoveDuration: 420
            delegate: T { required property int index; readonly property bool now: index === pw.line; width: ListView.view.width - 8; text: pw.lines?.[index]?.[1] || "· · ·"; wrapMode: Text.Wrap; font { family: O.display; pixelSize: root.full ? 30 : 23; weight: Font.Bold } color: now ? O.ink : index < pw.line ? O.ink_(0.22) : O.ink_(0.4); Behavior on color { ColorAnimation { duration: Theme.ms(260) } } MouseArea { anchors.fill: parent; onClicked: S.ctl("seek", pw.lines[index][0]) } } }
        Page { anchors.fill: parent; visible: !pw.lines && !!root.words?.text; T { width: parent.width; text: root.words?.text ?? ""; wrapMode: Text.Wrap; font.pixelSize: 16; lineHeight: 1.5 } }
        Column { visible: !!root.words && !pw.lines && !root.words.text; width: Math.min(420, parent.width); spacing: 12; T { width: parent.width; wrapMode: Text.Wrap; color: O.dim; lineHeight: 1.25; text: root.words?.instrumental ? "This one is instrumental." : root.words?.off ? "This file has no lyrics, neither inside it nor as a .lrc file beside it. They can be looked up in LRCLIB, an open database. That sends it the title, artist, album and length." : "No lyrics found." } Btn { visible: !!root.words?.off; text: "Look up lyrics online"; onClicked: { S.set("lyricsOnline", true); root.words = null; root.load(); } } }
        T { visible: !!(pw.lines || root.words?.text); anchors { right: parent.right; top: parent.top; topMargin: -36 } text: root.words?.source ?? ""; color: O.faint; font.pixelSize: 11 } } }
    Component { id: pFacts; Page { spacing: 2
        Repeater { model: root.facts ? [["Album artist", root.facts.albumartist], ["Track", [root.facts.track, root.facts.disc > 1 ? "disc " + root.facts.disc : ""].filter(x => x).join(", ")], ["Genre", root.facts.genre], ["Composer", root.facts.composer], ["Played", root.facts.plays ? S.many(root.facts.plays, "time") : "Not yet"], ["Size", (root.facts.size / 1e6).toFixed(1) + " MB"], ["File", root.facts.path]].filter(r => r[1]) : []
            Item { required property var modelData; width: parent.width; height: 32; T { width: 110; height: parent.height; text: modelData[0]; color: O.faint } T { x: 116; width: parent.width - 116; height: parent.height; text: modelData[1]; elide: Text.ElideMiddle } } }
        Row { topPadding: 12; spacing: 10; Btn { text: "Look up credits"; icon: "travel_explore"; onClicked: Nav.find(S.track.title + " " + S.track.artist, "track") } Btn { text: "Show the file"; icon: "folder_open"; onClicked: S.ask("reveal", { id: root.id }) } } } }
}
