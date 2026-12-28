#!/bin/sh
# Optional. Lets the app switch the fans between automatic and full speed; asks for your password.
# Adds exactly two files:  /usr/local/lib/aether-omen/fan-control  and  /usr/share/polkit-1/actions/org.aether.omen.policy
# install-fan-control.sh remove   takes both away again
cd "$(dirname "$0")" || exit 1
P=/usr/share/polkit-1/actions/org.aether.omen.policy; L=/usr/local/lib/aether-omen
if [ "$1" = remove ]; then [ -x $L/fan-control ] && sudo $L/fan-control auto; sudo rm -f $P $L/fan-control && sudo rmdir $L; exit; fi
sudo install -Dm755 -o root -g root fan-control $L/fan-control && sudo install -Dm644 -o root -g root org.aether.omen.policy $P && echo "Done. The fan buttons under Thermals work now."
