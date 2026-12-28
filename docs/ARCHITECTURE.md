# How the source is organised

| Folder | Holds |
|---|---|
| `apps/` | One folder per program: backend, launcher, services, menu entries, native source, packaging |
| `configs/` | Everything that belongs in `~/.config`. **The only copy** of all QML (`configs/quickshell`) and Hyprland Lua |
| `packaging/manifest.toml` | The one list of dependencies, builds and installed files |
| `tools/aether.py` | Reads that list: dependencies, builds, tests, staging, checks |
| `docs/` | This file, `APPS.md` (each program), `INSTALLER.md` (rules for the future installer) |
| `build/` | Results. Never committed; delete it at any time |

The Aether apps have an `ui` link into `configs/quickshell` and a `aether-*.lua` link into `configs/hypr/config`, so their own
`install.sh` works without a second copy. Many QML files are links to a shared one in `configs/quickshell/aether/components`,
`aether-wall/ui` or `aether-apps/ui`. That is why every program needs Aether Shell, and why Git has to keep links (`core.symlinks`).

## Placeholders

`@HOME@` stands for the home folder where a format cannot expand it itself: menu entries, service menus and
`configs/aether-wall/config.json`. `aether.py stage` fills it in. **Do not copy these files by hand** without doing the same.

## Build

    python3 tools/aether.py deps      # what is missing; prints the pacman command, installs nothing
    python3 tools/aether.py build     # all, or: build aether-omen aether-bars
    python3 tools/aether.py test      # Rust unit tests, in a home folder of their own
    python3 tools/aether.py check     # syntax, links, home paths, secrets, binaries
    python3 tools/aether.py stage     # what would be installed, laid out in build/stage/home

Builds run on a copy in `build/work`, so the source stays clean. Cargo uses the lock files (`--locked`). Only Aether Capture has
crates from outside, so only it needs the network, once. Logs are in `build/logs`.

`stage` also writes `build/stage/manifest.json`: every file with its component, checksum, mode and policy (`replace`, `backup`,
`default`), and the units to enable. An installer copies by that list and an uninstaller removes by it.

## Python

Aether Keys, Aether Apps and Sonora are ordinary packages with a `pyproject.toml` (`pip wheel apps/aether-keys`). Installed, each lives in a
folder of its own that is not on Python's path and is started from there; nothing goes into the system's or the user's site-packages.
Aether Keys and Aether Apps use the standard library only. Sonora needs PyGObject and requests, from pacman: a virtual environment would
have to share GStreamer's and PipeWire's system libraries anyway (`--system-site-packages`).

## Plugins that match one version

- `aether-bars` and Capture's `see` are Hyprland plugins. They fit exactly the Hyprland they were built against and must be rebuilt after
  each update. `aether-shell _login` does it for Aether Bars at login. Never overwrite a loaded plugin; see `apps/aether-bars/README.md`.
- `aether-files/style` and `nav` are Qt and KDE plugins. Rebuild them if a large Qt or KDE update stops them from loading.
