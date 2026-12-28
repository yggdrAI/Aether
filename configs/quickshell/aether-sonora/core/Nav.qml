pragma Singleton
import QtQuick
import Quickshell
Singleton {
    readonly property var pages: [["now", "Listen"], ["library", "Library"], ["spotify", "Spotify"], ["discover", "Discover"], ["sound", "Sound"], ["look", "Visualizer"]]
    property string page: "now"
    property string part: "albums"      // of the library
    property var open: null             // album, artist or playlist being looked at
    property var lookup: null           // words handed to Discover
    property bool still: false          // full screen, and nobody has moved the pointer for a while
    property var menu: null             // { x, y, items: [[icon, words, action], ...] }
    property bool typing: false
    function album(t: var): void { page = "library"; open = { kind: "album", key: t.key ?? t.akey, title: t.album ?? t.title, sub: t.albumartist ?? t.artist, art: t.art, year: t.year }; }
    function artist(name: string): void { page = "library"; open = { kind: "artist", key: name, title: name }; }
    function find(words: string, kind: string): void { lookup = { words, kind }; page = "discover"; }
}
