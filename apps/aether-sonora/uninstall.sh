#!/bin/bash
# Takes Aether Sonora away again. Your music files are never touched. Playlists, favourites and settings stay unless you add: all
here="$(cd "$(dirname "$0")" && pwd)"; cd "$HOME" || exit 1; C="$HOME/.config"; Q="$C/quickshell"
[ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] && real=1
if [ -e "$Q/aether/bar/NowPlaying.qml" ]; then if patch -R -p1 -s -f --dry-run < "$here/desktop.patch" >/dev/null; then patch -R -p1 -s -f --no-backup-if-mismatch < "$here/desktop.patch"; else echo "The bar, lock screen or shortcut names were changed since, so those lines stay. They do no harm."; fi; fi
if [ "$real" ]; then systemctl --user disable -q --now aether-sonora.service; timeout 3 qs -c aether-sonora ipc call aether-sonora close >/dev/null 2>&1; fi
sed -i '/^require("config.aether-sonora")$/d' "$C/hypr/hyprland.lua"
rm -f .local/bin/aether-sonora .local/share/applications/aether-sonora.desktop .local/share/icons/hicolor/scalable/apps/aether-sonora.svg "$C/systemd/user/aether-sonora.service" "$C/hypr/config/aether-sonora.lua" .local/state/aether-sonora/spotify.cred
rm -rf .local/lib/aether-sonora "$Q/aether-sonora" .cache/aether-sonora
[ "$1" = all ] && rm -rf "$C/aether-sonora" .local/state/aether-sonora
if [ "$real" ]; then systemctl --user daemon-reload; systemctl --user try-restart aether-shell.service; hyprctl reload >/dev/null; fi
echo "Removed. The sources stay in $here."
