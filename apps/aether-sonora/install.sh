#!/bin/bash
# Installs Aether Sonora for this user only; nothing here needs administrator rights.
# "install.sh build" makes the sound analyser anew from its source, if cargo is there.
set -e; cd "$(dirname "$0")"; here="$PWD"; C="$HOME/.config"; Q="$C/quickshell"; L="$HOME/.local/lib/aether-sonora"
for p in ffmpeg ffprobe pw-record pw-cli pw-metadata qs zenity systemd-creds; do command -v $p >/dev/null || { echo "Missing program: $p"; exit 1; }; done
python3 -c 'import gi, requests; gi.require_version("Gst", "1.0"); gi.require_version("GstApp", "1.0"); from gi.repository import Gst, GstApp; Gst.init(None); assert Gst.ElementFactory.find("pipewiresink")' 2>/dev/null || { echo "Missing: python-gobject, python-requests or the GStreamer plugin of PipeWire"; exit 1; }
if [ "$1" = build ]; then (cd dsp && cargo build --release --offline && cp target/release/aether-sonora-dsp ../aether-sonora-dsp && rm -rf target); fi
[ -x aether-sonora-dsp ] || { echo "aether-sonora-dsp is missing. Build it with: ./install.sh build"; exit 1; }
if [ ! -e "$Q/aether/bar/NowPlaying.qml" ]; then
  (cd "$HOME" && patch -p1 -s -f --dry-run < "$here/desktop.patch" >/dev/null) || { echo "The bar, lock screen or shortcut names differ from what this was made for. Nothing was changed."; exit 1; }
  (cd "$HOME" && patch -p1 -s -f --no-backup-if-mismatch < "$here/desktop.patch"); fi
mkdir -p "$L/aether-sonora"; install -m755 aether-sonora-cli aether-sonora-dsp "$L/"; install -m644 aether-sonora/*.py "$L/aether-sonora/"
install -Dm755 aether-sonora.sh ~/.local/bin/aether-sonora; install -Dm644 aether-sonora.service "$C/systemd/user/aether-sonora.service"
t=$(mktemp); sed "s|^Exec=aether-sonora|Exec=$HOME/.local/bin/aether-sonora|" aether-sonora.desktop > "$t"; install -Dm644 "$t" ~/.local/share/applications/aether-sonora.desktop; rm "$t"
install -Dm644 aether-sonora.svg ~/.local/share/icons/hicolor/scalable/apps/aether-sonora.svg
mkdir -p "$Q/aether-sonora/components"; cp -r ui/. "$Q/aether-sonora/"; for c in Icon Label Theme Under; do ln -sfn ../../aether/components/$c.qml "$Q/aether-sonora/components/$c.qml"; done
install -Dm644 aether-sonora.lua "$C/hypr/config/aether-sonora.lua"; grep -q '"config.aether-sonora"' "$C/hypr/hyprland.lua" || sed -i 's/^require("config.aether-snap")$/&\nrequire("config.aether-sonora")/' "$C/hypr/hyprland.lua"
[ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] || exit 0 # a trial in another folder ends here
systemctl --user daemon-reload; systemctl --user enable -q aether-sonora.service; systemctl --user restart aether-sonora.service; systemctl --user try-restart aether-shell.service; hyprctl reload >/dev/null || true
echo "Installed. Super+N opens the studio, Super+Shift+N the mini player."
