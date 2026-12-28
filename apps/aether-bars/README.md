# aetherbars

Window controls for Hyprland (rebuilt with `aether-shell bars`).

By default there is **no title bar**: the window's own content reaches the top edge,
and minimise / maximise / close float with no backing in the top-right corner. The icons
turn dark or light to suit what is behind them; a backing appears only where they could not
be read (`DECORATION_LAYER_OVER`). Only the buttons intercept the pointer; clicks
anywhere else in the top strip go to the app.

Options (set in `~/.config/hypr/hyprland.lua` via `hl.config({plugin = {aetherbars = {...}}})`):

| Option | Default | Meaning |
|---|---|---|
| `enabled` | `true` | Show the floating buttons |
| `title` | `false` | `true` restores the classic reserved title bar with centred title |
| `glass` | `0.55` | Opacity of the translucent button backing (0–1) |
| `height` | `32` | Height of the bar / button hit area |
| `col.bar`, `col.bar_inactive` | theme | Backing colour (also sets button pill tint) |
| `col.text`, `col.text_inactive` | theme | Icon colour |
| `col.hover`, `col.close` | theme | Button hover colours |

Window rules (used in `~/.config/hypr/config/aether-snap.lua`):

| Rule | Value | Meaning |
|---|---|---|
| `aetherbars:no_bar` | `1` | No buttons on this app |
| | `dialogs` | No buttons on its dialogs only (GNOME apps: they have their own close button) |
| | `cover` | Paint over the app's own buttons in the colour around them (Brave, VS Code) |
| `aetherbars:top` | `0`-`40` | Move the buttons down, to line up with a taller header |

Never copy a new `aetherbars.so` over the loaded one: that wipes its memory and crashes the session.
Unload it, move the new file into place, load it again. `aether-shell bars` does this.
