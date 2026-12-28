#!/bin/sh
# Aether Sonora: opens the windows; everything else goes to the service's own program.
B="$HOME/.local/lib/aether-sonora/aether-sonora-cli"
window() { timeout 3 qs -c aether-sonora ipc call aether-sonora "$@" >/dev/null 2>&1; }
start() { # drawn by the Radeon, so that the RTX can sleep
  export SONORA_VIEW="$1" SONORA_PAGE="$2" MALLOC_CONF="narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,background_thread:true" __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json QT_LOGGING_RULES="quickshell.io.socket.warning=false"
  exec qs -c aether-sonora --no-color; }
case "${1:-open}" in
  open) if window open "${2:-}"; then hyprctl dispatch 'hl.dsp.focus({ window = "title:^(Aether Sonora)$" })' >/dev/null; exit; fi; start studio "${2:-}" ;;
  toggle) if timeout 3 qs -c aether-sonora ipc call aether-sonora state 2>/dev/null | grep -q '"studio":true'; then window close; else exec "$0" open; fi ;;
  mini) window mini || start mini "" ;;
  log) journalctl --user -u aether-sonora --no-pager -n 50 ;;
  *) exec "$B" "$@" ;;
esac
