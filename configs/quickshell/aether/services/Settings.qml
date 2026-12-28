pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User choices that survive a restart: ~/.config/aether-shell/settings.json
Singleton {
    id: root
    property alias wallpaper: store.wallpaper
    property alias greyscaleWallpaper: store.greyscaleWallpaper
    property alias nightTemperature: store.nightTemperature
    property alias dnd: store.dnd
    property alias dndUntil: store.dndUntil // when Do Not Disturb ends by itself, 0 for never
    property alias night: store.night
    property alias radios: store.radios // what airplane mode turned off
    property alias recordAudio: store.recordAudio // none, system, mic or both
    property alias toastSeconds: store.toastSeconds
    property alias barExtras: store.barExtras // always or never
    property alias overBar: store.overBar // status bar over an immersive window
    property alias island: store.island // the pill at the top centre
    property alias islandNotes: store.islandNotes // it shows notifications, instead of the cards in the corner
    property alias islandMedia: store.islandMedia // it shows what is playing
    property alias islandEvents: store.islandEvents // Bluetooth, headphones, network, battery, downloads
    property alias islandPreview: store.islandPreview // words of a notification before it is opened
    property alias islandQuiet: store.islandQuiet // over a full screen program only what is urgent
    property alias islandSeconds: store.islandSeconds // how long news stays: 4 is normal
    property alias islandMotion: store.islandMotion // how lively it moves: 0 to 1.5
    property alias islandStill: store.islandStill // it only fades
    property alias islandOffset: store.islandOffset // pixels further down than the status bar's middle
    property alias islandDisplays: store.islandDisplays // all, or active for the display in use
    property alias clock: store.clock // 24, 12, or auto for what the system language uses
    function save(): void { file.writeAdapter(); }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/aether-shell/settings.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoadFailed: e => { if (e === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: store
            property string wallpaper: "/usr/share/noctalia/assets/noctalia-wallpaper.png"
            property bool greyscaleWallpaper: false
            property int nightTemperature: 4000
            property bool dnd: false
            property real dndUntil: 0
            property bool night: false
            property string radios: ""
            property string recordAudio: "system"
            property int toastSeconds: 6
            property string barExtras: "never"
            property string clock: "24"
            property bool overBar: false
            property bool island: true
            property bool islandNotes: true
            property bool islandMedia: true
            property bool islandEvents: true
            property bool islandPreview: true
            property bool islandQuiet: true
            property real islandSeconds: 4
            property real islandMotion: 1
            property bool islandStill: false
            property int islandOffset: 0
            property string islandDisplays: "all"
        }
    }
}
