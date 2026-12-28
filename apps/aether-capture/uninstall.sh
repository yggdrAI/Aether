#!/bin/bash
# Takes Aether Capture away again. Screenshots and recordings always stay. The library and settings stay unless you add: all
C="${XDG_CONFIG_HOME:-$HOME/.config}"; [ "$HOME" = "$(getent passwd "$(id -u)" | cut -d: -f6)" ] && real=1
[ "$real" ] && { systemctl --user disable --now aether-capture.socket; systemctl --user stop aether-capture.service; ~/.local/bin/aether-capture close; hyprctl plugin unload ~/.local/lib/aether-capture/aether-see.so >/dev/null; }
sed -i '/^require("config.aether-capture")$/d' "$C/hypr/hyprland.lua"
rm -f ~/.local/bin/aether-capture ~/.local/share/applications/aether-capture.desktop ~/.local/share/icons/hicolor/scalable/apps/aether-capture.svg "$C"/systemd/user/aether-capture.{service,socket} "$C/hypr/config/aether-capture.lua"
rm -rf ~/.local/lib/aether-capture "$C/quickshell/aether-capture"
[ "$1" = all ] && rm -rf ~/.local/state/aether-capture ~/.cache/aether-capture
[ "$real" ] && { systemctl --user daemon-reload; hyprctl reload >/dev/null; }
echo "Removed. The sources stay in ~/.local/share/aether-capture. The shell goes back to its old screenshots by itself."
