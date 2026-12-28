#!/bin/bash
# Removes Aether Nexus. Settings, keys and history stay unless you add --all.
set -uo pipefail; H="$HOME/.config/hypr/hyprland.lua"
if [ "${1:-}" != --files ]; then systemctl --user disable --now aether-nexus-window.service aether-nexus.service 2>/dev/null; fi
[ -f "$H" ] && sed -i '/^require("config.aether-nexus")$/d' "$H"
rm -f "$HOME/.config/hypr/config/aether-nexus.lua" "$HOME/.local/bin/aether-nexus" "$HOME/.config/systemd/user/aether-nexus.service" "$HOME/.config/systemd/user/aether-nexus-window.service" "$HOME/.local/share/applications/aether-nexus.desktop" "$HOME/.local/share/icons/hicolor/scalable/apps/aether-nexus.svg"
rm -rf "$HOME/.local/lib/aether-nexus" "$HOME/.config/quickshell/aether-nexus"
if [ "${1:-}" = --all ]; then
    command -v secret-tool >/dev/null && busctl --user call org.freedesktop.DBus / org.freedesktop.DBus NameHasOwner s org.freedesktop.secrets 2>/dev/null | grep -q true && secret-tool clear application aether-nexus
    rm -rf "$HOME/.config/aether-nexus" "$HOME/.local/state/aether-nexus"
fi
[ "${1:-}" = --files ] || { systemctl --user daemon-reload; hyprctl reload >/dev/null; }
echo "Aether Nexus is removed. The package stays in $(cd "$(dirname "$0")" && pwd)."
