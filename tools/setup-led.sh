#!/bin/sh
# Runs on the Pi, once, as the user that runs picoclaw. Asks for the sudo password.
# Lets the picoclaw user control the onboard LED and GPIO, also after reboots.
set -eu
user=$(id -un)
[ "$user" != root ] || { echo "Run this as the picoclaw user, without sudo" >&2; exit 1; }
sudo usermod -aG gpio "$user"
sudo tee /etc/udev/rules.d/99-spiky-led.rules >/dev/null <<'RULE'
SUBSYSTEM=="leds", KERNEL=="ACT|led0", RUN+="/bin/chgrp gpio /sys%p/brightness /sys%p/trigger", RUN+="/bin/chmod g+w /sys%p/brightness /sys%p/trigger"
RULE
sudo udevadm control --reload
sudo udevadm trigger --action=change --subsystem-match=leds
sudo udevadm settle
for f in /sys/class/leds/ACT /sys/class/leds/led0; do
    [ ! -e "$f/brightness" ] || ls -l "$f/brightness" "$f/trigger"
done
echo "$user is in these groups: $(id -nG "$user")"
echo "Now restart picoclaw (or reboot the Pi) so it picks up the gpio group."
