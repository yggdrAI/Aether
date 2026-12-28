# The programs

All dependencies, required and optional, are in `packaging/manifest.toml`; `python3 tools/aether.py deps NAME` shows what is missing.
`NAME` is also what `build`, `test` and `stage` take. Until there is an installer, installing means: `stage`, then copy from
`build/stage/home` by hand and `systemctl --user daemon-reload`. Removing means deleting the same files (`build/stage/manifest.json`).

| Program | Language | Build | Start |
|---|---|---|---|
| Aether Shell `aether-shell` | QML, sh, Python | none | `aether-shell.service` |
| Aether Wall `aether-wall` | QML, Python | none; shaders are compiled on first scan | `aether-wall.service` |
| Aether Lock `aether-lock` | QML, sh | none | `aether-lock` |
| Aether Apps `aether-apps` | QML, Python | none | `aether-apps.socket`, on demand |
| Aether Keys `aether-keys` | QML, Python, Lua | none | with its window |
| Aether Files `aether-files` | C++ (Qt, KDE), Python | `make` for `style`, `nav`, `icons` | loaded by Dolphin |
| Aether Bars `aether-bars` | C++ (Hyprland) | `make` | loaded by Hyprland |
| Aether Nexus `aether-nexus` | QML, Rust | `cargo`, no crates | two services |
| Aether Sonora `aether-sonora` | QML, Python, Rust | `cargo` in `dsp`, no crates | `aether-sonora.service` |
| Aether Omen `aether-omen` | QML, Rust | `cargo`, no crates | `aether-omen.service` |
| Aether Capture `aether-capture` | QML, Rust, C++ (Hyprland) | `cargo` with crates; `make` in `see` | `aether-capture.socket`, on demand |

The Aether apps can also be built and installed alone, into the running session: `apps/aether-nexus/build.sh`, then `install.sh`;
for the others `./install.sh build`. Each has an `uninstall.sh`; with `all` (Nexus: `--all`) it deletes settings too.

## Optional parts

- **Aether Shell**: Noctalia is the fallback when the shell stops. `systemd/optional/kdeconnect.service` starts KDE Connect outside Plasma;
  `stage` leaves it out. Recording in the Control Center needs the GStreamer packages.
- **Aether Files**: `settings.sh` writes Dolphin's settings, turns on the file index and sets the Qt style. It changes `kdeglobals` and `baloofilerc`, so it is
  never run by itself. `after-packages.sh` is for after installing Ark, Filelight or KFind.
- **Aether Omen** is made for the HP Omen 16. Elsewhere readings are missing and the fan buttons do nothing.
- **Aether Capture** works without `see`; menus are then found from the picture only.
- **Aether Nexus** needs a key for Anthropic or OpenAI, or Ollama, only for the assistant. Keys go to the keyring or `systemd-creds`, never to a file in plain text.
- **Aether Sonora** controls Spotify without a sign-in; playlists and search need a client ID of your own.

## Environment variables

None has to be set by hand in a normal Hyprland session started with uwsm.

| Variable | For |
|---|---|
| `HOME`, `XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE` | needed; the session sets them |
| `QT_PLUGIN_PATH` | Aether Files: finds the style. Set by `environment.d/60-aether-files.conf` |
| `QT_QPA_PLATFORMTHEME=qt6ct` | optional: colours of other Qt programs |
| `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` | **leave at their defaults**: parts of the shell, Aether Keys and the launchers use `~/.config` and `~/.local` directly |
| `AETHER_APPS_SOCKET`, `AETHER_APPS_PACMAN_CONF`, `AETHER_APPS_PRIV` | tests of Aether Apps |
| `OMEN_ROOT`, `AETHER_OMEN_RUNTIME`, `OMEN_QUIET` | trying Omen on copied `/sys` and `/proc` files |
| `AETHER_SONORA_RUNTIME`, `AETHER_CAPTURE_RUNTIME`, `NEXUS_RUNTIME`, `AETHER_RUNTIME` | another folder for the sockets, for trials |

## Work of others

| What | Where | Licence |
|---|---|---|
| hyprbars, the base of Aether Bars | `apps/aether-bars` | BSD 3-Clause, `apps/aether-bars/LICENSE` |
| JetBrains Mono | `configs/quickshell/{aether-omen,aether-capture}/fonts` | OFL 1.1, `LICENSE` beside it |
| Lucide icons, as outlines | `configs/quickshell/aether/components/Lucide.qml` | ISC |
| Material Symbols | a font from pacman; outlines are taken when `aether-glass` is built | Apache 2.0 |
| Breeze icon `applications-system` | `apps/aether-shell/icons/aether-settings.svg` | LGPL 3.0 or later |
| Dolphin's menu layout, changed | `apps/aether-files/kxmlgui/dolphinui.rc` | LGPL 2.0 or later (Dolphin's package) |
