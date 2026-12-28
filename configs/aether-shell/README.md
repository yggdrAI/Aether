# Aether desktop

Press **Super+/** for all shortcuts. **Super+Shift+Escape** switches between this desktop and Noctalia.

## Everyday commands
| Command | Does |
|---|---|
| `aether-shell check` | Quick health check |
| `aether-shell restart` | Restart the bar, dock and panels (apps stay open) |
| `aether-shell theme dynamic` | Look: `dynamic` (from what is behind the glass), `dark`, `light`, `aether` or `custom`; also in the control centre |
| `aether-shell bars` | Rebuild the window buttons (runs by itself at login after a Hyprland update) |
| `aether-shell log` | Recent messages, for troubleshooting |

## Customise
| To change | Edit |
|---|---|
| Colours, fonts, spacing, corner radius | `~/.config/quickshell/aether/components/Theme.qml` |
| Dock apps | Right-click an icon, or `~/.config/aether-shell/dock.json` |
| Wallpapers | Super+Shift+W; see `~/.config/aether-wall/README.md` |
| Night light warmth, pop-up time | `~/.config/aether-shell/settings.json` |
| Animations | Super+Shift+W, Motion; or `aether-shell motion` |
| Window borders, blur | `~/.config/hypr/config/aether-look.lua` |
| Shortcuts | `~/.config/hypr/config/aether.lua` and `binds.lua` |
| Auto-lock and screen-off times | `~/.config/hypr/hypridle.conf`, then `systemctl --user restart hypridle` |
| Lock screen | `~/.config/hypr/hyprlock.conf` |

The shell reloads by itself when its files are saved.

## Games on the RTX 4060
The desktop runs on the Radeon so the RTX 4060 can sleep. To use it for a program, start it with
`prime-run program`. In Steam, set the launch options to `prime-run %command%`.

## Updates
Update as usual. If `aether-shell check` says Quickshell was built for a different Qt version, look for a
newer `quickshell` package. Until there is one it may crash; Noctalia takes over if it keeps failing.
The locally rebuilt package is in `~/.local/share/desktop-backups/packages/`.

## If something goes wrong
- Bar or dock missing: Super+Enter opens a terminal, then run `aether-shell restart`.
- Stuck on the lock screen: Ctrl+Alt+F3, log in, run `pkill -USR1 hyprlock`, then go back (usually Ctrl+Alt+F1).

## Undo everything
`~/.local/share/desktop-backups/undo-aether.sh --dry-run` shows what would change; run it without
`--dry-run` to do it. System snapshots 9 to 14 also cover the package installs.

## Status bar
Transparent. Left: what is playing. Right: tray apps, microphone, volume, Wi-Fi, Bluetooth, battery, quick settings, notifications, time.

| Where | Click | Right-click | Scroll |
|---|---|---|---|
| Media (point at it for the buttons) | Media menu, choose a player | Play or pause | Skip |
| Microphone | Mute | Menu: level, who listens, input | Level |
| Volume | Mixer: master, each app, output, input | Mute | Volume |
| Wi-Fi, Bluetooth, battery | Menu | | |
| Quick settings | Small sheet | Control Center | |
| Bell | Notifications | Do Not Disturb | |
| Time | Calendar | 12 or 24 hours | |

A blue dot means: microphone in use, new notification, or playing. Amber is a warning, red is critical.
`~/.config/aether-shell/settings.json`: `clock` is `24`, `12` or `auto` (system language); `barExtras` `always` also shows workspaces, window title and system load.

Files in `~/.config/quickshell/aether/`: `bar/Bar.qml` and `bar/NowPlaying.qml`; `status/StatusIcons.qml` (icons); `status/Flyout.qml` (the one popup, each menu is a `status/*Page.qml`); `popup/` (parts all menus share); `components/Solid.qml` (icons of the bar), `Lucide.qml` (icons in the menus) and `Tone.qml` (colours).
Undo: `~/.local/share/desktop-backups/undo-bar.sh` (`--dry-run` lists the files); only the solid icons: `undo-solid-icons.sh`. Run them before `undo-mixer.sh` or `undo-motion.sh`, which go further back.

## Immersive mode
**Super+F11** lets the focused window cover the whole display; the status bar is hidden. Press it again to go back.
- The app is told it is maximised, so browsers keep their tabs. When an app goes fullscreen itself (F11, a video), nothing changes for it.
- `"overBar": true` in `settings.json` lets the status icons float above the window. They turn dark or light to suit it. Glass appears behind them only where they would be hard to read.
- The dock stays hidden until the pointer touches the bottom edge. It never shows together with the launcher, which has no icon there: press Super. The launcher is Aether Nexus (`~/.local/share/aether-nexus/README.md`); the older one built into the shell opens only if Nexus is missing.
- Window edges: every window has soft corners (`rounding = 18`), a very faint light edge and a wide shadow; snapped windows touch without a drawn line (`aether-look.lua`, edge colours in `services/Skin.qml`).
- Files: `~/.config/hypr/config/aether-immersive.lua` (behaviour), `bar/Backdrop.qml` (colours and glass) and `shell.qml` in `~/.config/quickshell/aether`.
- Undo it alone: `~/.local/share/desktop-backups/undo-immersive.sh`.

## Dock
Touch the middle of the bottom edge to show it. Left-click opens or focuses an app (again: its next window),
middle-click opens a new window, right-click shows windows and pinning.
- Sizes and magnification: the "Look" values at the top of `~/.config/quickshell/aether/dock/Dock.qml`.
- Icons: every app uses its own. Claude, ChatGPT and Settings use `~/.local/share/icons/hicolor/scalable/apps/aether-*.svg`.
- Speed: the `leave` timer and the `shown` animation in the same file.
- Order of pins: `~/.config/aether-shell/dock.json`. Pins for apps that are not installed stay hidden.

## Shortcuts
**Super+K** opens Aether Keys: find, change and create shortcuts, test keys, switch profiles. Super+Shift+/ is the quick view. Guide: `~/.local/share/aether-keys/README.md`. Undo it alone: `~/.local/share/desktop-backups/undo-aether-keys.sh`.

## Applications
**Super+I** opens the application manager: install, update and remove software, change icons and names, arrange the dock and launcher.
Guide and limits: `~/.local/share/aether-apps/README.md`. Undo it alone: `~/.local/share/desktop-backups/undo-app-manager.sh`.
- Dock: hold a pinned icon and drag to move it. Right-click for its name and icon, details or uninstall. Folders and separators are added on the Dock page.
- Launcher: right-click an app to pin, favourite, hide or change it. Ctrl+Tab steps through your categories.

## Windows and layouts
- Buttons: minimise, maximise and close float in the top-right corner of every window, with no bar behind them. The icons turn dark or light to suit the app; a small backing appears only where they could not be read. Rest on maximise for the layout menu.
  - GNOME apps leave a gap for them (`~/.config/gtk-4.0/gtk.css`, `gtk-3.0/gtk.css`). In Brave and VS Code they are painted over the app's own, which cannot minimise here. Dolphin's address bar is last in its toolbar, so nothing is underneath (`~/.local/share/kxmlgui5/dolphin/dolphinui.rc`).
  - Another app with its own buttons: add its class to the `"cover"` rule in `~/.config/hypr/config/aether-snap.lua`; `aetherbars:top` moves them down to line up. `plugin:aetherbars:title = true` brings back classic title bars.
  - Undo these fixes alone: `~/.local/share/desktop-backups/undo-window-buttons.sh`.
- New windows open freely, as on Windows: at a sensible size near the middle, 34 px apart, and nothing that is open moves. Settings: "Window Settings" in the launcher (Wallpapers > Windows), saved in `windows.json`. Behaviour: `~/.config/hypr/config/aether-float.lua`.
  - An app opens at the size you last gave it (`~/.local/state/aether-windows.lua`); dialogs keep their own and open over their window. Click to focus, and the window you use comes to the front.
  - A program started from the terminal no longer takes the terminal's place (`enable_swallow` is off).
- Snapped and maximised windows are free windows on an exact place, so others can lie over them. Edge to edge: `gaps_in = gaps_out = 0`, soft corners (`rounding = 18`), a gentle shadow (`aether-look.lua`).
- With classic title bars on (`plugin:aetherbars:title = true`), drag the bar to a screen edge for half, the top to maximise, a corner for a quarter.
- Super+Z layout menu, Super+Alt+arrows snap, Super+Alt+Z undo, Super+Alt+T tile all (again to free them), Super+Alt+D free all, Super+Alt+Space tile or free one, Super+D maximise, Super+M minimise.
- Mouse, as on Windows: drag the top 32 px of a window to move it, double-click there to maximise or restore, drag a side to change that side only and a corner to change both. Pulling a snapped or maximised window gives it its own size at once.
  - A plain click in that strip still reaches the app. Hold Shift to drag inside the app there (selecting text in the top row of a terminal).
  - Per app, in `aether-snap.lua`: rule `["aetherbars:drag"] = "0"` (off) or `"move"` (no double-click). Built into the button plugin, `~/.local/share/aether-bars`.
- Drag the line between snapped windows to resize them together. Drag a snapped window away and it gets its own size back.
- Undo the free windows alone: `~/.local/share/desktop-backups/undo-windows.sh`.
- Free area: draw any area on a grid. Save this: keeps the current arrangement in the menu (`layouts.json`).
- Layout list: `~/.config/quickshell/aether/services/Snap.qml`. Behaviour: `~/.config/hypr/config/aether-snap.lua`.
- The buttons are a Hyprland plugin in `~/.local/share/aether-bars`. If it does not match Hyprland it is skipped, nothing else breaks.
- Undo all of this: `~/.local/share/desktop-backups/undo-snap-glass.sh` (`--dry-run` first).

## Switching windows and the overview
- **Alt+Tab** (hold Alt): all windows, most recently used first, from every workspace. Tab goes on, Shift+Tab goes back, letting go of Alt switches. A quick tap goes straight to the previous window. Arrows, mouse, Delete (close) and Esc (stay) work too.
- **Super+Tab**: every window of each display, workspaces on top. Click or Enter opens; drag a window onto a workspace to move it; middle-click or Delete closes; right-click for more; 1 to 9 go to a workspace; Esc returns.
- **Dock**: rest on an icon to see that app's windows. Click, minimise, close, middle-click, or right-click for the menu.
- Pictures are only taken while they are on screen. The last small picture is kept so that previews appear at once.
- Files: `~/.config/hypr/config/aether-tasks.lua`, `~/.config/quickshell/aether/tasks/`, `services/Tasks.qml`. Undo: `~/.local/share/desktop-backups/undo-overview.sh`.

## Theme and glass
Settings: the Glass app in the launcher, the slider button in the control centre, or `aether-wall open glass`. Saved in
`~/.config/aether-shell/theme.json`; `parts` holds what single components have of their own.
- `components/Under.qml` knows the colours behind every panel; `services/Sampler.qml` takes the small pictures (96 px wide)
  when the front window or workspace changes, and every 1.5 s while a panel is open. The wallpaper's come from `aether-wall`.
- `components/Theme.qml`, `material()`: turns those colours into tint, density, border and shadow. Glass gets denser where
  text would be hard to read. `components/Glass.qml` draws it; Hyprland does the blur.
- Lock screen: `~/.config/hypr/hyprlock.conf`, colours from `hyprlock-theme.conf`, which the shell writes.
- One blur strength for the whole desktop (Hyprland has only one); the lock screen has its own.
- What the shell sees: `qs -c aether ipc call glass status`. Undo: `~/.local/share/desktop-backups/undo-glass.sh`.

## Lock screen

Super+L locks. Change how it looks under Wallpapers > Lock screen (or "Lock Screen Settings" in the launcher);
the settings are in `~/.config/aether-shell/lock.json`.

- `~/.config/quickshell/aether-lock/shell.qml` locks and checks the password through PAM (`/etc/pam.d/hyprlock`, unchanged).
  `face/` only draws. If it fails, a plain password field appears; if the program fails, hyprlock takes over.
- The password is invisible: type it and press Enter. Every key sends a wave through the wallpaper, a wrong password a red one.
  Esc starts over. Caps lock and a blocked account are still said in words. For the field: Password > Field in the settings.
- Three wrong passwords block the account for 10 minutes (the system's own faillock rule).
- Stuck? Ctrl+Alt+F3, log in, run `aether-lock rescue`, then go back with Ctrl+Alt+F1 or F2: hyprlock is there.
- The computer only goes to sleep once the screen is locked (`inhibit_sleep = 3` in `hypridle.conf`).
- Undo: `~/.local/share/desktop-backups/undo-lock.sh`

## Colours
- Shell: the named colours in `~/.config/quickshell/aether/components/Theme.qml`.
- Dolphin and other KDE/Qt apps: `~/.config/kdeglobals` and `~/.config/qt6ct/colors/aether.conf`; icons are the theme `~/.local/share/icons/aether-glass` (the earlier one, `aether-colour`, is still there).
- GTK apps: `~/.config/gtk-4.0/aether.css` and `gtk-3.0/aether.css`. Terminal: `~/.config/kitty/themes/aether.conf`.
- Window borders: `~/.config/hypr/config/aether-look.lua`. Grey wallpaper: Settings, Look in the wallpaper manager.

## Touchpad gestures
4 fingers up/down: volume. 3 fingers down: minimise everything that is on show, on all displays.
3 fingers up: bring back only the window that was in use at that moment; the others stay minimised (dock, Alt+Tab or
Super+Tab bring them back). With nothing to bring back, it does nothing. A tiled window that comes back alone floats at
its old place until the others are back. Sensitivity: the numbers at the top of `~/.config/hypr/config/aether-gestures.lua`.

## Files (Dolphin)
Dolphin is the normal package. Its look and settings: Wallpapers > Files (sizes, view, right-click menu, profiles);
glass, tint and corners: Wallpapers > Glass > Files (Dolphin). They follow the wallpaper, also in open windows.
- Glass comes from a Qt style, `~/.local/lib/qt6/plugins/styles/libaetherstyle.so`; source and rebuild: `make -C ~/.local/share/aether-files/style install`.
  If it ever fails to load after a Qt update, Dolphin simply looks plain; rebuild it.
- Folders are always blue, files coloured by type (colours: `HUES`, `C`, `RULES` in `~/.local/share/aether-files/icons/build.py`; then `build.py ~/.local/share/icons/aether-glass`).
- Right-click actions: `~/.local/share/kio/servicemenus/aether-*.desktop`, done by `~/.local/bin/aether-files`.
- Stars are normal KDE tags stored with the file. The index (Baloo) keeps names, dates and tags of the home folder only, never contents.
- After installing Ark, Filelight and the rest: run `~/.local/share/aether-files/after-packages.sh` once.
- Undo: `~/.local/share/desktop-backups/undo-dolphin.sh`

## Aether Omen (hardware)
Super+O. Load, heat, fans, power, battery, storage, network; power profiles; rules for games and battery (off until you switch them on).
- `~/.local/share/aether-omen`: sources, `install.sh` (`install.sh build` recompiles, needs rust), `uninstall.sh`, `README.md`.
- Service: `systemctl --user status aether-omen`. Terminal: `aether-omen status`, `aether-omen profile balanced`, `aether-omen help`.

## Notifications and Control Center
Super+A: notifications. Super+X: Control Center. Both also from the status bar, and from each other's header.
- Notifications: `services/Notifs.qml` (server, history, groups), `services/NotifConf.qml` (rules), `center/`. Rules are in `~/.config/aether-shell/notifications.json`,
  the history in `~/.local/state/aether-shell/notifications.json` (readable by you only; how long it is kept is set in the panel).
- Control Center: `control/`, one page per file; `services/{Vpn,Displays,Radio,KeyLight,Recorder,Hw}.qml`. Live readings come from the Aether Omen service.
- Kept display modes: `~/.config/aether-shell/displays.lua`; delete it to go back to `monitors.lua`.
- Undo: `~/.local/share/aether-control/uninstall.sh`

## Aether Sonora

The music studio: Super+N, mini player Super+Shift+N. Its own README is in `~/.local/share/aether-sonora`, with `install.sh`, `uninstall.sh` and `desktop.patch`,
which holds the lines it adds here: `bar/NowPlaying.qml` (the song in the bar), `services/Media.qml` (remembers the last active player) and `aether-lock/face/Song.qml`.

## Motion
Everything that moves takes its times, distances and style from one file, `~/.config/aether-shell/motion.json`. Change it in
Wallpapers > Motion (also "Motion Settings" in the launcher), or with `aether-shell motion`:
`motion minimal` (cinematic, fluid, minimal, performance), `motion off`, `motion reduced on`, `motion speed 1.3`, `motion workspaces slide`. It counts at once.
- Hyprland's half is `~/.config/hypr/config/aether-motion.lua`: windows, workspaces, layers, popups, shadows. Do not set animations anywhere else.
- The shell's half is in `components/Theme.qml` (`Theme.ms`, `time`, `away`, `style`); all Aether apps share it. New parts use these, never fixed times.
- Minimising to the dock: Hyprland has no such effect, so `aether/motion/Ghost.qml` draws a picture of the window that travels. The real window is handled by Hyprland and never depends on it: without a picture within 110 ms it fades. Three-finger swipes keep their own fade, which follows the fingers.
- On battery: smaller shadows, and the wallpaper does not move along.
- Undo it alone: `~/.local/share/desktop-backups/undo-motion.sh` (`--dry-run` lists the files).

## Island (top centre)
Part of the shell: `services/Island.qml` decides what is shown, `island/` draws it. Order: volume, microphone and brightness; then events (song, battery, Wi-Fi, Bluetooth, downloads); then notifications; then what goes on (recording, download, music).
Click opens it, right-click dismisses, leaving it closes it. Hidden over fullscreen windows and in Super+F11 mode, except for news. While it is on, the volume display (`overlays/Osd.qml`) and the notification cards (`center/Toasts.qml`) step aside.
- `qs -c aether ipc call island enable false` / `true`: off and on
- `qs -c aether ipc call island notifications false`: notifications as cards in the corner again
- `qs -c aether ipc call island toggle | status | tell battery`
- Undo: `~/.local/share/desktop-backups/undo-island.sh`
