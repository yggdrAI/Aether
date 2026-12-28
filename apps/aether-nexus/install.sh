#!/bin/bash
# Installs Aether Nexus for this user. Can be run again to update; settings and keys are kept.
#   install.sh           everything
#   install.sh --files   only copies the files: no services, no Hyprland (for a trial in another HOME)
set -euo pipefail
P="$(cd "$(dirname "$0")" && pwd)"; L="$HOME/.local/lib/aether-nexus"; H="$HOME/.config/hypr"
for need in qs curl python3; do command -v $need >/dev/null || { echo "Needed but not installed: $need"; exit 1; }; done
[ -x "$P/aether-nexus-bin" ] || { echo "aether-nexus-bin is missing. Build it with ./build.sh"; exit 1; }
[ -e "$HOME/.config/quickshell/aether/components/Theme.qml" ] || [ "${1:-}" = --files ] || { echo "The desktop theme (~/.config/quickshell/aether) is missing"; exit 1; }
mkdir -p "$L" "$HOME/.local/bin" "$HOME/.config/quickshell/aether-nexus" "$HOME/.config/systemd/user" "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps" "$H/config"
install -m755 "$P/aether-nexus-bin" "$L/aether-nexus.new"; mv "$L/aether-nexus.new" "$L/aether-nexus"; ln -sfn "$L/aether-nexus" "$HOME/.local/bin/aether-nexus"
cp -a --remove-destination "$P/ui/." "$HOME/.config/quickshell/aether-nexus/"
install -m644 "$P"/install/*.service "$HOME/.config/systemd/user/"
sed "s#@BIN@#$HOME/.local/bin/aether-nexus#" "$P/install/aether-nexus.desktop" > "$HOME/.local/share/applications/aether-nexus.desktop"
install -m644 "$P/install/aether-nexus.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/"
install -m644 "$P/install/aether-nexus.lua" "$H/config/"
if [ -f "$H/hyprland.lua" ] && ! grep -q 'config.aether-nexus' "$H/hyprland.lua"; then
    cp "$H/hyprland.lua" "$P/hyprland.lua.before"
    # Before the lines that look at all shortcuts, or else at the end
    if grep -q '^require("config.aether-keys")' "$H/hyprland.lua"; then sed -i '/^require("config.aether-keys")/i require("config.aether-nexus")' "$H/hyprland.lua"; else echo 'require("config.aether-nexus")' >> "$H/hyprland.lua"; fi
fi
[ "${1:-}" = --files ] && { echo "Files copied"; exit; }
systemctl --user daemon-reload
systemctl --user enable aether-nexus.service aether-nexus-window.service 2>/dev/null
systemctl --user restart aether-nexus.service; systemctl --user restart aether-nexus-window.service
hyprctl reload >/dev/null; sleep 1; E="$(hyprctl configerrors)"; [ -z "$(echo "$E" | tr -d '[:space:]')" ] || { echo "Hyprland reports:"; echo "$E"; }
echo "Aether Nexus is ready: press Super"
