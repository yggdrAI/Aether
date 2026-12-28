#!/bin/bash
# Installs Aether Omen for this user only; nothing here needs administrator rights.
# Run from ~/.local/share/aether-omen. Rebuilds the service when cargo is there, otherwise uses the built one beside this script.
set -e; cd "$(dirname "$0")"; C="${XDG_CONFIG_HOME:-$HOME/.config}"
if command -v cargo >/dev/null && [ "$1" = build ]; then (cd src && cargo build --release --offline && cp target/release/aether-omen ../aether-omen-bin && rm -rf target); fi
[ -x aether-omen-bin ] || { echo "aether-omen-bin is missing. Build it with: ./install.sh build"; exit 1; }
install -Dm755 aether-omen-bin ~/.local/lib/aether-omen/aether-omen.new; mv ~/.local/lib/aether-omen/aether-omen.new ~/.local/lib/aether-omen/aether-omen
install -Dm755 aether-omen ~/.local/bin/aether-omen; install -Dm644 aether-omen.service "$C/systemd/user/aether-omen.service"
sed "s|^Exec=aether-omen|Exec=$HOME/.local/bin/aether-omen|" aether-omen.desktop > /tmp/oo.$$ && install -Dm644 /tmp/oo.$$ ~/.local/share/applications/aether-omen.desktop; rm -f /tmp/oo.$$
install -Dm644 aether-omen.svg ~/.local/share/icons/hicolor/scalable/apps/aether-omen.svg
rm -rf "$C/quickshell/aether-omen.new"; mkdir -p "$C/quickshell/aether-omen.new"; cp -r --no-dereference ui/. "$C/quickshell/aether-omen.new/"; rm -rf "$C/quickshell/aether-omen"; mv "$C/quickshell/aether-omen.new" "$C/quickshell/aether-omen"
if [ -f "$C/hypr/hyprland.lua" ]; then install -Dm644 aether-omen.lua "$C/hypr/config/aether-omen.lua"; grep -q '"config.aether-omen"' "$C/hypr/hyprland.lua" || sed -i 's/^require("config.aether-apps")$/&\nrequire("config.aether-omen")/' "$C/hypr/hyprland.lua"; fi
[ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] || exit 0 # a trial in another folder ends here
systemctl --user daemon-reload; systemctl --user enable aether-omen.service; systemctl --user restart aether-omen.service; hyprctl reload >/dev/null || true
echo "Installed. Super+O opens it, Super+Shift+O shows the overlay."
