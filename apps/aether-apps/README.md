# Application manager

Open: Super+I, the launcher ("Application Manager"), the grid button in the launcher, or `aether-apps`.
In the dock or launcher, right-click an app for its name and icon, details or uninstall.

    aether-apps [open [section]]           overview apps discover updates packages aur flatpak appimages
                                         dock launcher looks storage health startup activity settings
    aether-apps open app|personalise|uninstall ID
    aether-apps undo                       take back the last personalisation change
    aether-apps check | status | log       look for updates now / services / messages

## Parts
- `~/.config/quickshell/aether-apps`      the window. Uses the shell's Theme, so colours follow the wallpaper.
- `~/.local/share/aether-apps/aetherapps`   the backend (Python, standard library only)
- `aether-apps.socket/.service`           starts the backend when the window connects; it stops after 90 idle seconds
- `aether-apps-check.timer/.service`      looks for updates daily (Settings), then exits
- `~/.config/aether-apps`                 settings, changed desktop entries, icon collections
- `~/.config/aether-shell/dock.json`, `launcher.json`   dock and launcher layout, shared with the shell
- `~/.local/state/aether-apps`            operation logs, history, automatic backups
- `~/.config/hypr/config/aether-apps.lua` Super+I and the window rule

## How it stays safe
- Every operation is worked out first and shown with its exact commands. Only that review can be approved, once.
- One operation at a time. If pacman runs elsewhere, it waits. Stopping is offered only while nothing is being changed.
- Only pacman and similar fixed commands get administrator rights, through polkit, which asks each time. No password is ever seen or stored.
- Update checks use a private copy of the package lists, so checking never leads to a partial upgrade.
- Kernel, boot, graphics driver and desktop packages need a typed confirmation to remove; pacman, glibc and the like are refused.
- Your own icons can be SVG, PNG, WebP or ICO. From an ICO the largest picture is kept, as PNG.
- Files in /usr/share are never edited. Your changes are copies in ~/.local/share/applications and ~/.local/share/aether-apps/icons.

## What it cannot do, and why
- Update one repository package alone: Arch supports only full upgrades. Flatpak and AUR apps can be updated one by one.
- Permissions for pacman, AUR or AppImage programs: they run with your full rights. Only Flatpak has a sandbox to configure.
- Separate sound from microphone in a Flatpak: the sound permission covers both. The portal setting only affects apps that ask.
- Icons on the wallpaper: nothing here draws them. "Desktop folder" puts the entry in ~/Desktop, visible in the file manager.
- "Recently used" counts only what is started from the dock, launcher or this window.
- Hyprland autostart: simple `hl.exec_cmd("…")` lines can be changed. The desktop's own lines are locked.
- Flatpak apps and launchers appear after logging out and in once, the first time Flatpak is set up.
- An AUR build can ask for the password several times. A warning list in a recipe is a hint, never proof that it is safe.
- App data is found by name, so the list on an app's Storage tab can miss or mismatch folders. Nothing there is preselected.
- Repository order is shown but not changed here, because it decides which version of a package wins.
- Undo covers personalisation. To undo package changes, use the snapshots in the boot menu (limine and snapper).

## Uses the internet for
Your pacman mirrors, archlinux.org (news, security tracker), the AUR and Flathub if used, GNOME's review service (ratings) and
project servers (screenshots). The last two can be switched off in Settings. Nothing about you is sent beyond the request itself.

