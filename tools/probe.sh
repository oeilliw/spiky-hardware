#!/bin/sh
# Runs on the Pi, as the user that runs picoclaw. Read-only: changes nothing.
workspace=${SPIKY_WORKSPACE:-$HOME/.picoclaw/workspace}
echo "== System"; uname -srm
[ -r /proc/device-tree/model ] && { tr -d '\0' < /proc/device-tree/model; echo; }
echo "User: $(id)"
echo "== picoclaw"; ps -eo user:20,comm | grep -i "[p]icoclaw" || echo "not running"
echo "Home folder:"; ls -A "$HOME" 2>&1
echo "Workspace $workspace:"; ls "$workspace" "$workspace/skills" 2>&1
echo "== Tools"
for t in gpioget gpioset gpioinfo; do command -v "$t" || echo "$t: missing"; done
command -v gpioget >/dev/null && gpioget --version | head -n 1
echo "== Buses and devices"
found=0
for d in /dev/gpiochip* /dev/i2c-* /dev/spidev* /dev/ttyUSB* /dev/ttyACM* /dev/video*; do
    [ -e "$d" ] && { ls -l "$d"; found=1; }
done
[ "$found" = 1 ] || echo "none found"
echo "== LEDs"; ls -l /sys/class/leds/ACT/ /sys/class/leds/led0/ 2>/dev/null
echo "== GPIO lines"; command -v gpioinfo >/dev/null && gpioinfo
exit 0
