# Aether Keys, the shortcut manager

Open: Super+K, the dock, the launcher, or `aether-keys`. Super+Shift+/ opens the small quick view.

    aether-keys [open [page]]    shortcuts apps conflicts test profiles history sources new
    aether-keys find WORDS       aether-keys find how do I move a window
    aether-keys check KEYS       who uses it: aether-keys check super shift s
    aether-keys list | conflicts | history | sources | profile [NAME] | undo | backup | export [FILE]

## Parts
- `~/.config/quickshell/aether-keys`        the window. Uses the shell's Theme, so colours follow the wallpaper.
- `~/.local/share/aether-keys/aether-keys`   the backend (Python, standard library only). Runs only while the window is open.
- `~/.config/hypr/config/aether-keys.lua`   notes every shortcut your files set, then puts your changes on top
- `~/.config/hypr/config/aether-keys.lua`    Super+K, Super+Shift+/ and the window rules
- `~/.config/aether-keys`                   your changes: `state.json`, and `changes.lua` made from it for Hyprland
- `~/.local/share/aether-keys/backups`, `~/.local/state/aether-keys`   backups and history

## How it stays safe
- Your Hyprland files are never edited. The profile "Default" is those files exactly as they are.
- Hyprland test-reads the whole configuration with a change before it is written. If it reports a problem afterwards, the change is taken back.
- A combination that is in use is refused until you confirm turning the old one off. The old one is kept and can be restored.
- There is a backup before every change, and every change can be undone.
- In kitty, VS Code, Micro and Alacritty it writes only their own shortcut files. Everything else is read-only.
- Keys are aether-captured only in the focused Aether Keys window, through the Wayland protocol made for it.

## What it cannot do, and why
- Show shortcuts of apps that publish none. They are listed under Applications, "Do not tell".
- Change shortcuts of apps without a documented file for them (Dolphin, the GNOME apps).
- See extension shortcuts in VS Code.
- See keys pressed in other windows. Wayland does not allow it, on purpose.
- Offer screen recording: no recorder that works here is installed. A shortcut for one can be made as a command.

