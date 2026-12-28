pragma Singleton
import QtQuick
import Quickshell

// Where the window is, and what lies on top of it
Singleton {
    id: root
    property string page: "overview"
    property string search: ""
    property string filter: "all"
    property string cat: ""
    property string app: ""
    property string sel: ""        // chosen shortcut
    property var edit: null        // { mode: new | edit | copy, item, keys, type, params }
    property var plan: null        // profile waiting for approval
    property var backup: null
    property bool busy: false
    property string keys: ""       // last combination that was aether-captured
    property string message: ""
    property bool bad: false
    property bool canUndo: false
    readonly property var sections: [["overview", "space_dashboard", "Overview"], ["shortcuts", "keyboard", "Shortcuts"], ["apps", "apps", "Applications"], ["conflicts", "rule", "Conflicts"], ["test", "play_circle", "Test keys"], null,
        ["profiles", "layers", "Profiles"], ["history", "history", "History and backups"], ["sources", "travel_explore", "Sources"]]
    function go(name: string): void { if (sections.some(s => s && s[0] === name)) page = name; }
    function show(f: string, c: string): void { search = ""; filter = f; cat = c; app = ""; sel = ""; page = "shortcuts"; }
    function open(id: string): void { search = ""; filter = "all"; cat = ""; app = ""; page = "shortcuts"; sel = id; }
    function say(text: string, isBad: bool, undo: bool): void { message = text; bad = isBad ?? false; canUndo = undo ?? false; hush.interval = Math.max(4500, text.length * 75); hush.restart(); }
    Timer { id: hush; onTriggered: root.message = "" }
}
