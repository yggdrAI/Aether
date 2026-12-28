# Aether Control Center
Notifications (Super+A) and quick settings (Super+X), part of the aether shell (Quickshell). No service of its own: `aether-shell.service` runs it.

| Part | Uses |
|---|---|
| Notifications | the shell's own server on org.freedesktop.Notifications: actions, inline replies, links, pictures, sound |
| Sound | PipeWire and WirePlumber |
| Wi-Fi, VPN | NetworkManager |
| Bluetooth | BlueZ |
| Power | power-profiles-daemon, UPower |
| Night light | hyprsunset |
| Display modes | Hyprland; a new mode goes back after 12 seconds unless you keep it |
| Live readings | the Aether Omen service, only while the panel is open |
| Recording | desktop portal, GStreamer (Radeon encoder), ffmpeg: `record.py` |

Keyboard: arrows or Tab walk, Enter and Space use, Left and Right move a slider, Escape goes back.
On a notification: Enter opens it, Space shows all of it, R replies, Delete removes it. With the mouse, drag it to the right.

- Its QML is in `configs/quickshell/aether` (`control/`, `center/`, `services/`); `record.py` is installed to `~/.local/share/aether-control/`.
- A keyboard backlight slider appears by itself if the kernel offers one.
