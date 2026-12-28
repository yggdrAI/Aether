#!/bin/bash
# Run once after installing ark, filelight, kfind, kactivitymanagerd...: glass for those apps, and "Recent Files" in the sidebar.
A=~/.local/share/applications; mkdir -p $A
for a in ark filelight kfind; do s=/usr/share/applications/org.kde.$a.desktop; [ -f $s ] && [ ! -e $A/org.kde.$a.desktop ] && sed -E "s/^Exec=(\S+)/Exec=\1 -style aether/; s/^\[Desktop Entry\]/&\nX-Aether-Files=1/" $s > $A/org.kde.$a.desktop && echo "$a: glass"; done
[ -x /usr/lib/kactivitymanagerd ] && cp -n ~/.local/share/user-places.xbel ~/.local/share/user-places.xbel.before-recent && python3 ~/.local/share/aether-files/places.py ~/.local/share/user-places.xbel "$HOME" --recent
kbuildsycoca6 >/dev/null 2>&1; echo done
