pragma Singleton
import QtQuick
QtObject {
    property string page: ""
    property int id: 0          // the aether-capture an open page is about
    property var guard: null    // the editor sets this: may one leave?
    readonly property var pages: [["overview", "layout-dashboard", "Overview"], ["aether-capture", "camera", "Capture"], ["record", "video", "Record"], ["editor", "pencil-ruler", "Editor"], ["library", "images", "Library"], ["settings", "settings", "Settings"]]
    function known(p: string): bool { return p === "clip" || pages.some(x => x[0] === p); }
    function go(p: string, what: var): void { if (!known(p)) return; const f = () => { guard = null; id = what ?? 0; page = p; }; if (guard && (p !== page || (what ?? 0) !== id) && !guard(f)) return; f(); }
}
