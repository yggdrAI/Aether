pragma Singleton
import QtQuick
import Quickshell
import qs.engine

// Where the manager is and what is selected in it
Singleton {
    id: root
    property bool open: false
    property string page: "all"
    property string collection: ""  // opened collection
    property string selected: ""    // path shown in the side panel
    property string search: ""
    property string category: ""
    property var spaces: []         // workspaces to apply to; empty means every one
    property string display: "*"    // display to apply to
    property var undo: null         // assignments before the last Apply
    property var asking: null       // open source picker: { done, schedules }
    readonly property var sections: [
        ["all", "grid_view", "All wallpapers"], ["live", "animation", "Live"], ["video", "movie", "Video"], ["favourites", "favorite", "Favourites"], ["recent", "history", "Recently used"], null,
        ["collections", "photo_library", "Collections"], ["slideshows", "slideshow", "Slideshows"], ["schedules", "schedule", "Schedules"], null,
        ["workspaces", "space_dashboard", "Workspaces"], ["monitors", "desktop_windows", "Monitors"], null, ["windows", "select_window", "Windows"], ["files", "folder", "Files"], ["glass", "blur_on", "Glass"], ["motion", "transition_slide", "Motion"], ["island", "call_to_action", "Dynamic Island"], ["lock", "lock", "Lock screen"], ["settings", "tune", "Settings"]]
    function go(name: string): void { if (sections.some(s => s && s[0] === name)) { page = name; collection = ""; } }
    // The places the current target covers, as assignment keys
    function keys(): var { const d = display; return spaces.length ? spaces.map(s => `${d}:${s}`) : [`${d}:*`]; }
    function apply(src: var): void {
        const all = !spaces.length;
        undo = { assign: Config.c.assign, perWorkspace: Config.c.perWorkspace, perMonitor: Config.c.perMonitor };
        Config.edit(c => {
            if (all) for (const k of Object.keys(c.assign)) if (display === "*" || k.startsWith(display + ":")) delete c.assign[k];
            for (const k of keys()) Engine.put(c, k, src);
            if (!all) c.perWorkspace = true;
            if (display !== "*") c.perMonitor = true;
        });
        if (src.type === "wallpaper") Engine.note(src.id);
        Library.say(`Applied to ${target()}`);
    }
    function revert(): void { const u = undo; undo = null; if (u) { Config.edit(c => Object.assign(c, u)); Library.say("Undone"); } }
    function ask(done: var, schedules: bool): void { asking = { done, schedules }; }
    function target(): string { return (spaces.length ? `workspace${spaces.length > 1 ? "s" : ""} ${spaces.join(", ")}` : "every workspace") + (display === "*" ? "" : ` on ${display}`); }
    onOpenChanged: if (!open) { undo = null; asking = null; for (const m in Engine.preview) Engine.setPreview(m, ""); } else { Library.scan(); spaces = Config.c.perWorkspace ? [Engine.workspace] : []; display = "*"; if (!selected) selected = Engine.showing[Engine.monitor]?.path ?? ""; }
}
