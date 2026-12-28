pragma Singleton
import QtQuick
import Quickshell

// Where clicks go, so buttons never need to know how a panel is built
Singleton {
    // The shell's own memory and graphics settings must not reach apps: they
    // would hide the NVIDIA GPU from games
    readonly property list<string> cleanEnv: ["env", "-u", "MALLOC_CONF", "-u", "__EGL_VENDOR_LIBRARY_FILENAMES"]
    function app(args: list<string>): void { Quickshell.execDetached([...cleanEnv, "uwsm", "app", "--", ...args]); }
    function script(action: string): void { Quickshell.execDetached([...cleanEnv, Quickshell.env("HOME") + "/.local/bin/aether-shell", "do", action]); }
    // Aether Nexus is the launcher; without it, the one built in here opens
    function launcher(): void { Quickshell.execDetached([...cleanEnv, "sh", "-c", 'n="$HOME/.local/bin/aether-nexus"; if [ -x "$n" ]; then "$n" toggle && exit; fi; exec "$HOME/.local/bin/aether-shell" do launcher']); }
    function power(): void { Ui.show("session"); }
    function glass(): void { Quickshell.execDetached([...cleanEnv, Quickshell.env("HOME") + "/.local/bin/aether-wall", "open", "glass"]); }
    function motion(): void { Quickshell.execDetached([...cleanEnv, Quickshell.env("HOME") + "/.local/bin/aether-wall", "open", "motion"]); }
    // Pictures of the screen wait until the panel is gone
    property string next: ""
    function after(action: string): void { next = action; gone.restart(); }
    Timer { id: gone; interval: 480; onTriggered: script(next) }
    function hardware(): void { Quickshell.execDetached([...cleanEnv, Quickshell.env("HOME") + "/.local/bin/aether-omen", "open"]); }
    function lock(): void { script("lock"); }
    function systemMonitor(): void { app(["kitty", "--class", "btop", "-o", "confirm_os_window_close=0", "-e", "btop", "--force-utf"]); }
}
