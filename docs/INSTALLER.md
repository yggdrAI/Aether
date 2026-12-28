# Rules for the installer (not written yet)

`install.sh` at the top of the repository does not exist on purpose. `tools/aether.py` provides what it will need.

| Rule | Where it stands |
|---|---|
| Only Arch and CachyOS | to do: read `/etc/os-release`; `deps` already refuses without pacman |
| Hyprland with Lua configuration | to do: compare versions; tested with 0.57.2 only |
| Dependencies first | `deps` gives the list and exit code 1. Ask before `sudo pacman`, the only step with administrator rights |
| Build from source | `build` |
| Never as root | `aether.py` refuses root |
| Copy by list | `stage`, then `build/stage/manifest.json` |
| Do not overwrite silently | policy `default`: only if missing. `backup`: copy the old file first. `replace`: program files; if the checksum differs from the last installed list, treat as `backup` |
| Remember what was installed | keep the manifest in `~/.local/state/aether/`, with the path of the backup |
| Ask about services | `enable` in the manifest; ask for each component with `optional_component` |
| Loaded Hyprland plugins | unload, move into place, load. Writing over one crashes the session |
| Uninstall | remove files whose checksum still matches, put backups back, disable units, keep settings unless asked |
| Fan helper of Omen | separate, `install-fan-control.sh`, asks for the password itself |

## To decide first

1. **Graphics.** The services, and the launchers of all windows, force Mesa's EGL (`__EGL_VENDOR_LIBRARY_FILENAMES`), and Aether Wall and Aether Lock
   force `radeonsi`. This is right for AMD, alone or beside NVIDIA. With only an NVIDIA card it would mean drawing on the
   processor or not at all; on Intel the video driver is wrong. The installer has to detect this and write a drop-in or an environment file.
2. **Password rules.** Aether Lock signs in through `/etc/pam.d/hyprlock`, which the package `hyprlock` provides.
3. **The desktop entry of Hyprland.** `configs/hypr/hyprland.lua` loads the parts of all programs. A partial installation leaves shortcuts without a program.

## The programs' own install.sh

The four Aether apps still have theirs. They install into the running session at once, enable services without asking and change
`hyprland.lua`. They are fine for working on one app, and are not the base for the common installer.
