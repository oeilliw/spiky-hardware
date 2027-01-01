#!/bin/sh
# Control the Raspberry Pi's onboard ACT LED through sysfs.
set -eu

dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
root=${SPIKY_LED_ROOT:-/sys/class/leds}
saved=${SPIKY_LED_STATE:-$dir/.normal-trigger}

die() { echo "error: $*" >&2; exit 1; }
usage() { die "usage: led.sh on | off | blink COUNT | auto | status"; }

# The active trigger is the one shown in [brackets].
trigger() { sed -n 's/.*\[\([^]]*\)\].*/\1/p' "$led/trigger"; }
level() { echo "$1" > "$led/brightness"; }

# Stop the system driving the LED, remembering what it normally does.
take_over() {
    now=$(trigger)
    if [ "$now" != none ]; then
        echo "$now" > "$saved"
        echo none > "$led/trigger"
    fi
}

case ${1:-}:$# in
on:1|off:1|auto:1|status:1) ;;
blink:2)
    case $2 in [1-9]|1[0-9]|20) ;; *) die "blink count must be 1 to 20" ;; esac ;;
*) usage ;;
esac

led=
for name in ACT led0; do
    [ -e "$root/$name/brightness" ] && { led=$root/$name; break; }
done
[ -n "$led" ] || die "no onboard LED found in $root"
if [ "$1" != status ]; then
    [ -w "$led/brightness" ] && [ -w "$led/trigger" ] ||
        die "no permission to control the LED; run 'sh tools/setup-led.sh' in the spiky-hardware project on the Pi"
fi

case $1 in
on) take_over; level 1; echo "LED is on" ;;
off) take_over; level 0; echo "LED is off" ;;
blink)
    old_trigger=$(trigger)
    old_level=$(cat "$led/brightness")
    restore() {
        if [ "$old_trigger" = none ]; then level "$old_level"
        else echo "$old_trigger" > "$led/trigger"; fi
    }
    trap restore EXIT
    trap 'exit 1' HUP INT TERM
    take_over
    level 0
    i=0
    while [ "$i" -lt "$2" ]; do
        sleep 0.25; level 1
        sleep 0.25; level 0
        i=$((i + 1))
    done
    sleep 0.25
    echo "LED blinked $2 times" ;;
auto)
    if [ "$(trigger)" = none ]; then
        normal=mmc0
        [ ! -s "$saved" ] || normal=$(cat "$saved")
        echo "$normal" > "$led/trigger"
    fi
    echo "LED is back to normal ($(trigger))" ;;
status)
    now=$(trigger)
    if [ "$now" != none ]; then echo "LED is automatic ($now)"
    elif [ "$(cat "$led/brightness")" = 0 ]; then echo "LED is off"
    else echo "LED is on"; fi ;;
esac
