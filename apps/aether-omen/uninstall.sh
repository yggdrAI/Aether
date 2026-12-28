#!/bin/bash
# Takes Aether Omen away again. Your settings and measurements stay unless you add: all
C="${XDG_CONFIG_HOME:-$HOME/.config}"; [ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] && real=1
if [ "$real" ]; then ~/.local/bin/aether-omen profile balanced 2>/dev/null; sleep 1.5; systemctl --user stop aether-omen-bench.service aether-omen-overlay.service 2>/dev/null; systemctl --user disable --now aether-omen.service; timeout 3 qs -c aether-omen ipc call aether-omen close >/dev/null 2>&1; fi
sed -i '/^require("config.aether-omen")$/d' "$C/hypr/hyprland.lua"
rm -f ~/.local/bin/aether-omen ~/.local/share/applications/aether-omen.desktop ~/.local/share/icons/hicolor/scalable/apps/aether-omen.svg "$C/systemd/user/aether-omen.service" "$C/hypr/config/aether-omen.lua"
rm -rf ~/.local/lib/aether-omen "$C/quickshell/aether-omen"
[ "$1" = all ] && rm -rf "$C/aether-omen" ~/.local/state/aether-omen ~/.cache/aether-omen
if [ "$real" ]; then systemctl --user daemon-reload; hyprctl reload >/dev/null; [ -e /usr/local/lib/aether-omen/fan-control ] && echo "The fan helper is still there: ~/.local/share/aether-omen/install-fan-control.sh remove"; fi
echo "Removed. The sources stay in ~/.local/share/aether-omen."
