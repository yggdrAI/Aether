# Wallpapers

**Super+Shift+W** opens the manager. Everything below can be done there.

| Shortcut | Does |
|---|---|
| Super+Shift+W | Open the wallpaper manager |
| Super+Ctrl+Shift+W | Next wallpaper |
| Super+Alt+W | Previous wallpaper |
| Super+Ctrl+W | Random wallpaper |
| Super+Shift+L | Live wallpapers on or off |
| Super+Ctrl+S | Slideshows on or off |

Change them in `~/.config/hypr/config/aether-wall.lua`. Super+W (Firefox) and Super+Shift+S (scratchpad)
were already in use. In the manager: `/` or Ctrl+F searches, Ctrl+O imports, double-click applies.

## Adding wallpapers
Drop files on the manager, press Import, or copy them into `~/Pictures/Wallpapers/`. Each folder there is a
category; add your own. Pictures: JPG, PNG, WebP. Moving: MP4, WebM, MKV, MOV, GIF.

**Write a live wallpaper:** copy one of the `.frag` files in `~/Pictures/Wallpapers/Live/` and edit it. It is a
GLSL shader that gets `time` (seconds) and `res` (pixels). `aether-wall check` shows any mistake in it.

## What shows where
The first of these that is set wins:
1. this workspace on this display
2. this display
3. this workspace
4. the default

Each can be a wallpaper, a collection, a slideshow or a schedule.

## Commands
`aether-wall` followed by `next`, `prev`, `random`, `live`, `slideshow`, `pause`, `mute`, `set FILE [WORKSPACE]`,
`import FILE... [--to CATEGORY]`, `collections export|import FILE`, `scan`, `status`, `check`, `restart` or `log`.

## Files
| Path | Holds |
|---|---|
| `~/.config/aether-wall/config.json` | All settings. Edits are picked up when saved |
| `~/.local/state/aether-wall/state.json` | Slideshow positions, recently used |
| `~/.cache/aether-wall/` | Thumbnails and lighter video copies. Safe to delete |
| `~/.config/quickshell/aether-wall/` | The program: `engine` (logic), `render` (drawing), `ui` (manager) |
| `~/.config/systemd/user/aether-wall.service` | Starts and stops with the Aether shell |

**Add a transition:** add a `k == 9` case to `render/transition.frag`, its name to `names` in `render/Surface.qml`
and `kinds` in `ui/SettingsPage.qml`, then run
`/usr/lib/qt6/bin/qsb --qt6 -o transition.frag.qsb transition.frag` in `render`.

## Limits
- Wayland backgrounds belong to a display, not a workspace. The wallpaper changes when you switch, but
  cannot be attached to the moving workspace. The Slide transition moves the same way.
- Frame rate and resolution limits for videos work by making a lighter copy once. Until it is ready, the original plays.
- Video is decoded on the Radeon, which drives the screen, so the RTX 4060 can sleep or belong to games.

## Undo
`~/.local/share/desktop-backups/undo-wallpaper.sh` returns to the shell's simple wallpaper. Your pictures stay.
