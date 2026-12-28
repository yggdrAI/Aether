#!/bin/bash
# Installs Aether Capture for this user only; nothing here needs administrator rights.
# "install.sh build" builds the service first (needs cargo); otherwise the built one beside this script is used.
set -e; cd "$(dirname "$0")"; C="${XDG_CONFIG_HOME:-$HOME/.config}"; L=~/.local/lib/aether-capture
if [ "$1" = build ]; then (cd src && cargo build --release && cp target/release/aether-capture ../aether-capture-bin && rm -rf target); fi
[ -x aether-capture-bin ] || { echo "aether-capture-bin is missing. Build it with: ./install.sh build"; exit 1; }
install -Dm755 aether-capture-bin $L/new; mv $L/new $L/aether-capture; install -Dm755 aether-capture ~/.local/bin/aether-capture
# The eye, built here for the Hyprland that is installed. Moved into place, never written over: the running one is in use.
eye() { (cd see && make) >see/build.log 2>&1 || { echo "The plugin that finds menus could not be built (see/build.log). Capture works without it."; return 0; }
  cmp -s see/aether-see.so $L/aether-see.so && return 0; [ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] && hyprctl plugin list 2>/dev/null | grep -q 'Plugin aether-see' && hyprctl plugin unload $L/aether-see.so >/dev/null
  install -Dm755 see/aether-see.so $L/see.new; mv $L/see.new $L/aether-see.so; install -Dm644 see/aether-see.so.version $L/aether-see.so.version; }
eye
for u in service socket; do install -Dm644 aether-capture.$u "$C/systemd/user/aether-capture.$u"; done
mkdir -p ~/.local/share/applications; sed "s|^Exec=aether-capture|Exec=$HOME/.local/bin/aether-capture|" aether-capture.desktop > ~/.local/share/applications/aether-capture.desktop
install -Dm644 aether-capture.svg ~/.local/share/icons/hicolor/scalable/apps/aether-capture.svg
N="$C/quickshell/aether-capture"; rm -rf "$N.new"; mkdir -p "$N.new"; cp -r --no-dereference ui/. "$N.new/"; rm -rf "$N"; mv "$N.new" "$N"
if [ -f "$C/hypr/hyprland.lua" ]; then install -Dm644 aether-capture.lua "$C/hypr/config/aether-capture.lua"; grep -q '"config.aether-capture"' "$C/hypr/hyprland.lua" || sed -i 's/^require("config.aether-omen")$/&\nrequire("config.aether-capture")/' "$C/hypr/hyprland.lua"; fi
[ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] || exit 0 # a trial in another folder ends here
systemctl --user daemon-reload; case "$(sed -n 's/.*"phase":"\([a-z]*\)".*/\1/p' "$XDG_RUNTIME_DIR/aether-capture/state.json" 2>/dev/null)" in recording|paused|saving) echo "A recording is running: the new service starts after it." ;; *) systemctl --user stop aether-capture.service 2>/dev/null || true ;; esac
systemctl --user enable --now aether-capture.socket; hyprctl reload >/dev/null || true
if [ "$(cat $L/aether-see.so.version 2>/dev/null)" = "${HYPRLAND_INSTANCE_SIGNATURE%%_*}" ]; then hyprctl plugin list | grep -q 'Plugin aether-see' || hyprctl plugin load $L/aether-see.so >/dev/null; else echo "Hyprland was updated: log in again, then run this once more, so that menus are found exactly."; fi
echo "Installed. Super+Ctrl+Print opens it; Print aether-captures an area."
for p in gpu-screen-recorder tesseract-data-eng; do pacman -Qq $p >/dev/null 2>&1 || echo "Still useful: sudo pacman -S $p"; done
