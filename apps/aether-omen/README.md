# Aether Omen 3

Hardware monitor, task manager, diagnostics, recordings, game overlay and benchmarks for one laptop: HP Omen 16 (Ryzen 7 7840HS, RTX 4060 Laptop, Radeon 780M) with CachyOS and Hyprland.

**Open it:** Super+O, the app menu, or `aether-omen`. **Overlay:** Super+Shift+O. In the window: Ctrl+1 to 9 and Ctrl+Tab for pages, Ctrl+F search, Ctrl+D engineering detail, Ctrl+M compact, F11 full screen, Esc close.

## How it is built

| Part | What it does |
|---|---|
| `aether-omen daemon` (Rust, no third-party code) | The only part that reads hardware and changes anything. A user service, never root |
| Window (`ui/`, Quickshell/QML) | Shows and asks. Draws on the Radeon, so it never wakes the RTX |
| 3D scene (`ui/fx/board.frag`, `ui/ui/Board.qml`) | One model of the laptop, ray marched on the Radeon and shared by all pages. Height and light of a chip are its load, colour is its heat, lit memory chips and battery cells are what is in use, fans turn with their sensors. The arrangement is schematic |
| Overlay (`ui/overlay.qml`) | A small program of its own, only while it is shown |
| Benchmarks (`aether-omen worker …`) | Each in its own systemd unit with a time and memory limit, only while one runs |

They talk over a socket only you can open (`$XDG_RUNTIME_DIR/aether-omen.sock`, mode 0600), one JSON object per line. No request runs a command. Every setting is checked against a fixed list (`src/src/conf.rs`).
The Control Center reads the same socket.

New in 3 (28 December 2026): battery rules, programs that end with their last window, suggestions, list of changes.

Source files: `power.rs` profiles and times on battery, `apps.rs` closing programs, `advice.rs` suggestions, `kinds.rs` what services are for, `main.rs` loop, `serve.rs` requests, `hw.rs` sensors, `nv.rs` NVIDIA, `procs.rs` processes, `units.rs` services and startup, `diag.rs` scans, `rec.rs` recordings, `game.rs` MangoHud, `bench.rs` and `gl.rs` tests, `auto.rs` rules, `hypr.rs` screen rate, `os.rs` system calls.

## Install, start, remove

    ~/.local/share/aether-omen/install.sh          # `install.sh build` compiles first, needs cargo
    ~/.local/share/aether-omen/uninstall.sh        # `all` also deletes settings, recordings and results

Needs: Quickshell, Hyprland, systemd, power-profiles-daemon, UDisks, the NVIDIA driver, the Inter and Material Symbols fonts. JetBrains Mono, for the game overlay, is included (`ui/fonts`, OFL licence). After a change to `board.frag`: `/usr/lib/qt6/bin/qsb --glsl "300 es,330" -O -o board.frag.qsb board.frag` (package qt6-shadertools).
For frame rates: `sudo pacman -S mangohud lib32-mangohud`.
For the "Full speed" fan button: `install-fan-control.sh` once, with your password; `install-fan-control.sh remove` undoes it.

Commands: `aether-omen status | json | profile ID | set KEY VALUE | play PROGRAM | overlay | record NAME | record stop | scan MODE | log | help`
Steam: Properties, Launch options: `/home/YOU/.local/bin/aether-omen play %command%`

## Where things are

| | |
|---|---|
| Settings | `~/.config/aether-omen/config.json` |
| Overlay settings for MangoHud, one file a game | `~/.config/aether-omen/overlay/` (never `~/.config/MangoHud`) |
| Recordings, results, last scan | `~/.local/state/aether-omen/` |
| Exports | `~/Documents/Aether Omen/` |

Recordings are deleted after 30 days or above 200 MB together; both can be changed, and a pinned one stays. A recording takes about 0.1 kB a second.

## Where the figures come from

The page Diagnostics, Sensors shows this live, with the age of every reading. "–" or "N/A" means there is no reading; nothing is estimated.

| Reading | Source |
|---|---|
| Load, clocks, switches, waiting | /proc/stat, cpufreq, /proc/pressure |
| Heat of the processor and each core | k10temp; the Radeon's gpu_metrics |
| Chip power | amdgpu PPT: processor and Radeon together |
| "At its power / heat limit" | gpu_metrics throttle bits 0-3 / 4-6, or 99 °C and more |
| RTX | NVML, only while the card is awake. If nobody uses it, no questions for 30 s at a time so that it can sleep |
| Memory, swap, modules | /proc/meminfo, zram, spd5118 |
| Disk, SSD health | /sys/block, UDisks (SMART) |
| Network | /sys/class/net, nl80211, ICMP to the router |
| Fans, battery | hp-wmi (steps of 100 rpm), power_supply |
| Process: processor, memory | /proc. 100 % is the whole processor |
| Process: disk | /proc/PID/io, only your own programs |
| Process: network | the kernel's TCP counters, only your own programs. **UDP is not counted** (video calls, much of the web's QUIC) |
| Process: RTX, Radeon | NVML; DRM fdinfo. Never a share of the total |
| Frame rate | MangoHud, every single frame; 1 % and 0.1 % lows need 1000 and 10000 frames |

Units: GiB for memory (1024), GB for disks and traffic (1000).

## What it may change, and what it needs for that

| Action | Through | Asks first |
|---|---|---|
| Profile | power-profiles-daemon; screen rate over Hyprland's socket (not saved in its files); brightness over logind | no |
| End, pause a program | signals, only your own; the number and start time must still match | yes |
| Priority, threads | setpriority, sched_setaffinity; only your own | no |
| Your services | systemctl --user | to stop, restart, switch off |
| System services | systemctl; the system asks for your password | yes |
| Startup entries | a small file in `~/.config/autostart` that hides the entry; /etc is not touched | to switch off |
| Fans full / automatic | the optional helper, polkit | no |

Protected and refused: the desktop session, the compositor, systemd, D-Bus, sound, login, network and Omen's own service.
Programs left without a window are asked to end if you allow it (Applications); nothing is ever ended by force by itself. The load test needs a confirmation, mains power and a temperature sensor, and stops at your heat limit, when the charger is pulled, with the button, and when nobody watches any more.

## Not possible on this laptop

| | Why |
|---|---|
| Voltages, clock offsets, fan curves | no supported interface; a wrong fan curve can overheat it |
| RTX power limit | the driver offers no setting here |
| A mode above Performance | the firmware has three modes |
| Charge limit, battery cycles and temperature | the firmware does not offer or report them |
| Power of the processor alone | RAPL can only be read by root |
| Disk and network of other users' programs | Linux keeps them private |
| PCIe traffic of the RTX | reading it blocks for 20 ms each time, so it is left out; the link itself is shown |
| Frame rates of games started without `aether-omen play` | nothing outside the game can count its frames |

## Troubles

- *"The monitoring service is not running"*: `systemctl --user status aether-omen`, `aether-omen log`.
- *No frame rate*: is MangoHud installed, was the game started with `aether-omen play`? A game with its own launcher needs it on the launcher.
- *The RTX does not sleep*: GPU Lab, "Keeping it awake", lists the programs.
- *Two overlays*: take `mangohud` out of the game's other launch options.
- *The Radeon benchmark varies*: it also draws the desktop.
- *Trial without touching the laptop*: `OMEN_ROOT=folder` with copies of /sys and /proc files, plus `AETHER_OMEN_RUNTIME`, `XDG_CONFIG_HOME`, `XDG_STATE_HOME`, `OMEN_QUIET=1`.

## Tests and measurements (27 December 2026)

30 unit tests (`cd src && cargo test`). Beyond those, by hand and script:

- Readings against ps, /proc, hwmon and sysfs: processor 5.3 / 5.4 %, network 2.14 / 2.13 MB/s, 496 / 497 processes, no value different beyond the moment between two readings.
- On a made-up laptop: battery, game and workload rules and the way back, own profiles, brightness, heat warning, restart during a game, settings of version 1, recording, CSV, export and import, broken files, clearing up, 24 h history over a restart.
- Load test: refuses without confirmation, on battery and above 30 minutes; stops at the limit, by button, when unplugged and when nobody watches. **This was with a simulated temperature**; on the real chip only the refusal on battery and the short benchmarks were run.
- Frame rates: glxgears 59.8 by its own count, 60.0 here. **No real game was tried.**
- Window: every page, five sizes, compact, animation off, dialogs, player, hologram, clicked in a private compositor.

Not tried: suspend and resume, days of running, 90 s sustained test, a full network throughput test, the fan helper with this version, brightness on the real screen.

The window of version 2 was measured on battery (scene at 20 pictures a second; 30 when plugged in, not measured), the rest plugged in.

| Cost, percent of one of 16 threads | Version 1 | Version 2 |
|---|---|---|
| Window, Overview | 9.0 | 9 |
| Window, processor page | 8.6 | 12 |
| Window, hologram | | 4 |
| Window, pages without the scene | | 2 |
| Window with animation switched off, battery page | | 0 |
| Window, memory (PSS) | 67-72 MB | 92 MB |
| Radeon at its lowest clock, for the scene | | 10-21 % |
| Service, window open | 2.6 | 2.4 |
| Service, no window | 0.4 | 0.3-0.7 |
| Service, memory (PSS) | 22-24 MB | 27-30 MB |

| Benchmark, Balanced, plugged in | Result |
|---|---|
| Processor, one thread / all | 7 762 / 78 226 units/s |
| RTX / Radeon, 1920x1080 scene | 1651 / 547 frames/s (Radeon varied by 20 %) |
| Memory read / write / copy, delay | 54.5 / 16.6 / 21.2 GB/s, 109 ns |
| SSD read / write in order | 5987 / 3874 MB/s |

The units are Omen's own: compare runs with each other, not with other programs.
