pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Choices about notifications: ~/.config/aether-shell/notifications.json
// "apps" holds only what differs from the normal behaviour of an app.
Singleton {
    id: root
    readonly property var spans: ({ session: 0, day: 864e5, week: 6048e5, month: 2592e6 })
    readonly property var tones: [["message-new-instant", "Chime"], ["message", "Message"], ["bell", "Bell"], ["complete", "Complete"], ["dialog-information", "Soft"], ["window-attention", "Attention"]]
    readonly property var normal: ({ popup: true, sound: true, level: "normal", through: false, block: false })
    readonly property string keep: spans[store.keep] === undefined ? "week" : store.keep
    readonly property alias sound: store.sound
    readonly property alias volume: store.volume
    readonly property string tone: tones.some(t => t[0] === store.tone) ? store.tone : tones[0][0]
    readonly property alias urgentThrough: store.urgentThrough
    readonly property alias apps: store.apps
    function set(key: string, value: var): void { store[key] = value; later.restart(); }
    function rule(app: string): var { return Object.assign({}, normal, store.apps[app] ?? {}); }
    function setRule(app: string, key: string, value: var): void {
        const all = Object.assign({}, store.apps), one = Object.assign({}, all[app] ?? {});
        if (normal[key] === value) delete one[key]; else one[key] = value;
        if (Object.keys(one).length) all[app] = one; else delete all[app];
        store.apps = all; later.restart();
    }
    Timer { id: later; interval: 200; onTriggered: file.writeAdapter() }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/aether-shell/notifications.json"
        blockLoading: true; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: if (!later.running) reload()
        JsonAdapter {
            id: store
            property string keep: "week"        // session, day, week or month
            property bool sound: true
            property real volume: 0.5
            property string tone: "message-new-instant"
            property bool urgentThrough: true   // urgent ones also pop up in Do Not Disturb
            property var apps: ({})
        }
    }
}
