import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.components

// What is playing, as words only: nothing here can be pressed. Part of Obsidian Sonora; its settings switch it off.
Row {
    id: root
    property color ink
    property bool wanted: false
    readonly property var p: Mpris.players.values.find(p => p.isPlaying) ?? null
    visible: wanted && (p?.trackTitle ?? "") !== ""; spacing: 8
    FileView { path: Quickshell.env("HOME") + "/.config/obsidian-sonora/config.json"; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: try { root.wanted = JSON.parse(text()).lock !== false; } catch (e) {} }
    Icon { name: "music_note"; size: 17; fill: 1; height: 22; color: root.ink }
    Label { height: 22; width: Math.min(implicitWidth, 420); textFormat: Text.PlainText; color: root.ink; font.pixelSize: 13; text: [root.p?.trackTitle, root.p?.trackArtist].filter(x => x).join(", ") }
}
