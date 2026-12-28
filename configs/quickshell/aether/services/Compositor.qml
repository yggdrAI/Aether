pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland runs a Lua config, so every dispatch must be an hl.dsp expression.
Singleton {
    readonly property int workspace: Hyprland.focusedWorkspace?.id ?? 1
    readonly property bool fullscreen: Hyprland.focusedWorkspace?.hasFullscreen ?? false

    function focusWorkspace(id: int): void {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`);
    }

    function minimise(h: var): void { Hyprland.dispatch(`function() AetherWindows.hide("address:0x${h.address}") end`); }
    function handle(toplevel: var): var { return Hyprland.toplevels.values.find(t => t.wayland === toplevel) ?? null; }

    // The generic Wayland request doesn't follow windows across workspaces here
    function focusWindow(toplevel: var): void {
        const h = Hyprland.toplevels.values.find(t => t.wayland === toplevel);
        if (h) Hyprland.dispatch(`function() AetherWindows.focus("address:0x${h.address}") end`); // also restores it if minimised
        else toplevel.activate();
    }
}
