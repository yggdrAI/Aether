# Aether Capture

Screenshots, screen recordings, an editor and a library, for Hyprland. Everything stays on this computer: there is no
network code in it at all.

## Keys

| Keys | What |
|---|---|
| Print | Area: drag, or click what is lit (window, dialog, menu, panel). Scroll or Tab goes further in or out. Enter saves, Ctrl+C copies, E edits, L takes the last area, Esc leaves |
| Super+Print | The screen you are on |
| Super+Shift+Print | The active window |
| Ctrl+Print | Start or stop recording |
| Super+Ctrl+Print | Open the window |
| Super+Alt+Print | Save the instant replay |

They can be changed in Aether Keys (Super+K). Settings, Shortcuts shows what Hyprland has now and names conflicts.
In the editor every tool has a letter, shown when you rest on it.

From a terminal: `aether-capture help`.

## What it needs

| Package | For | Without it |
|---|---|---|
| grim, wl-clipboard, ffmpeg, quickshell | everything | does not work |
| gpu-screen-recorder | recording, pause, both sounds at once, instant replay, single windows | wf-recorder records |
| wf-recorder | NVENC, and as a second way | only NVENC is missing |
| tesseract-data-eng | reading English text | reading text says so |
| zxing-cpp | QR and barcodes | no codes |

`sudo pacman -S gpu-screen-recorder wf-recorder tesseract-data-eng`

## What it recognises

- **Exactly, from the desktop**: windows, dialogs, file dialogs, open menus and submenus, tooltips, bar, dock, island, panels and
  notifications, in the order they lie on each other. Menus come from `see/`, a small plugin inside Hyprland that only
  answers when asked.
- **From the picture**: dialogs and menus drawn inside a window (web pages) if they have a shadow, cards, and pictures. This is
  a search for rectangles, so it can miss some. A dialog without a shadow is reached by scrolling, not lit by itself.

The plugin fits one version of Hyprland only. After an update of Hyprland it is left out by itself; log in again and run
`./install.sh`. Until then menus are found only if they stand out in the picture.

## Install, remove, go back

`./install.sh` (or `./install.sh build` after changing the source), `./uninstall.sh`, `./uninstall.sh all` also drops the
library and settings. Pictures and recordings always stay. No administrator rights.

## How it is built

- `src/`: the service, Rust. systemd starts it at the first request (`aether-capture.socket`) and it leaves after 45 s
  without work. It alone takes pictures, runs the recorders, writes files and the library.
- `ui/`: Quickshell. `shell.qml` is the window, `select.qml` choosing an area, `live.qml` the countdown, toolbar, clicks,
  keys and drawing, `pins.qml` pinned pictures. Each is its own small program and ends when it is done.
- They talk in lines of JSON over `$XDG_RUNTIME_DIR/aether-capture.sock`. The desktop shell only watches
  `$XDG_RUNTIME_DIR/aether-capture/state.json`.
- `aether-capture.lua`: the keys, and what tells the toolbar about clicks and keys. Only on while a recording asks for it.
- Library and settings: `~/.local/state/aether-capture/library.db`. Small pictures and unfinished parts of recordings:
  `~/.cache/aether-capture`.

## Measured on this computer (28 December 2026)

| | |
|---|---|
| Service, idle | 3 MB, gone after 45 s |
| First answer when it was not running | 23 ms |
| Print until you can choose | about 215 ms |
| Things inside windows found | 50 ms after the picture, before the selection is visible |
| Highlight moving, on a 165 Hz test screen | 6.1 ms per frame, 1 slow frame in 358 |
| Window open | 78 MB |
| Recording 1080p60, H.264 on the Radeon | 2 % of one core, 42 MB |
| The same with NVENC | 16 % of one core, 369 MB, RTX awake |
| The same with x264 | about 2.4 cores |

Measured with wf-recorder over 6 s each. gpu-screen-recorder was not installed yet.

## Privacy and safety

- The microphone is off until you switch it on, and the toolbar, status bar and island show every recording.
- Blur, pixelate and redact do not cover: the area is filled anew from what lies around it, so nothing hidden can be computed
  back. The **original stays in the library**, marked private, unless you choose to delete originals in the settings.
- A workflow runs a command only after you allowed exactly that text. Changing it takes the permission back.
- An existing file is never replaced. Deleting means the trash, except for originals of redacted pictures if you chose so.
- Instant replay is off, keeps its pictures in memory only, and never starts by itself.

## What is not possible, or not there

- **Scrolling screenshots**: Wayland lets no program scroll another one.
- **One window as a recording** only through the system's own picker.
- **Password fields** cannot be recognised. Known password programs and sign-in titles are left out of the shown keys; switch
  keys off before typing secrets.
- **The toolbar in full-screen recordings**: it is hidden while you do not use it, but is in the picture while it is visible.
- **Trimming** does not encode again, so a cut can start up to one key frame earlier.
- **Descriptions of pictures by a local model** are not built: the installed model reads text only.
- NVENC copies every frame to the RTX and wakes it. The Radeon is the better choice here.
- Key names in recordings follow the US layout.

## When something is wrong

- `aether-capture log` shows the service, `aether-capture status` what it is doing.
- Nothing answers: `systemctl --user restart aether-capture.socket`.
- "Recording does not start": is gpu-screen-recorder installed? Then try the encoder "x264 on the processor".
- Recording was cut off by a crash: parts stay in `~/.cache/aether-capture/parts` for a week.
