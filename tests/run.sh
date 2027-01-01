#!/bin/sh
# Tests gpio.sh against fake libgpiod tools, so no hardware is needed.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
cleanup() {
    for f in "$tmp"/gpio/*; do
        case $f in *.log|*.timer|*'*') continue ;; esac
        read -r pid _ < "$f" && kill "$pid" 2>/dev/null || true
    done
    rm -rf "$tmp"
}
trap cleanup EXIT
export SPIKY_GPIO_STATE="$tmp/gpio" SPIKY_PINS="$tmp/pins" FAKE_LOG="$tmp/log" FAKE_VALUE=0 FAKE_API=2
export PATH="$PWD/tests/fakebin:$PATH"
cat > "$SPIKY_PINS" <<'P'
# comment
button gpiochip0 17 in low 0
buzzer gpiochip0 27 out high 2000
relay gpiochip1 5 out low 500
lamp gpiochip0 22 switch high 0
fan gpiochip0 23 switch low 0
P
gpio() { sh skills/spiky-gpio/scripts/gpio.sh "$@"; }
eq() { [ "$2" = "$3" ] || { printf 'FAIL %s\nwant: %s\ngot:  %s\n' "$1" "$2" "$3"; exit 1; }; echo "ok   $1"; }
refuses() {
    label=$1; shift; : > "$FAKE_LOG"
    if gpio "$@" >/dev/null 2>&1; then echo "FAIL $label"; exit 1; fi
    eq "$label" "" "$(cat "$FAKE_LOG")"
}
eq "list" 5 "$(gpio list | wc -l | tr -d ' ')"
for FAKE_API in 1 2; do
    eq "active-low read, v$FAKE_API" on "$(gpio read button)"
done
: > "$FAKE_LOG"; gpio pulse relay 200 >/dev/null
eq "active-low pulse, v2" "gpioset --chip gpiochip1 --hold-period 200ms --toggle 0 5=0
gpioset --chip gpiochip1 --hold-period 10ms --toggle 0 5=1" "$(cat "$FAKE_LOG")"
FAKE_API=1; : > "$FAKE_LOG"; gpio pulse buzzer 1500 >/dev/null
eq "pulse, v1" "gpioset --mode=time --sec=1 --usec=500000 gpiochip0 27=1
gpioset --mode=time --sec=0 --usec=10000 gpiochip0 27=0" "$(cat "$FAKE_LOG")"
refuses "unknown pin" pulse nope 100
refuses "over limit" pulse relay 501
refuses "pulse on input" pulse button 1
refuses "read on output" read buzzer
refuses "zero duration" pulse buzzer 0
refuses "bad duration" pulse buzzer '1;id'
refuses "missing duration" pulse buzzer

refuses "pulse on switch" pulse lamp 100
refuses "on for a pulse-only pin" on relay
refuses "on for an input" on button
for bad in 0 -5 1.5 10m 86401; do refuses "on time $bad" on lamp "$bad"; done
refuses "off with a time" off lamp 5

eq "switch status, unset" "lamp has not been set since the last restart" "$(gpio status lamp)"
: > "$FAKE_LOG"; FAKE_API=2
gpio on lamp >/dev/null; eq "switch stays on" "lamp is on until turned off" "$(gpio status lamp)"
read -r first _ < "$tmp/gpio/lamp"
gpio on lamp >/dev/null
gpio off lamp >/dev/null; eq "switch stays off" "lamp is off" "$(gpio status lamp)"
if kill -0 "$first" 2>/dev/null; then echo "FAIL old holder still running"; exit 1; fi
FAKE_API=1; gpio on fan >/dev/null; eq "active-low switch, v1" "fan is on until turned off" "$(gpio status fan)"
eq "switch commands" "gpioset --chip gpiochip0 22=1
gpioset --chip gpiochip0 22=0
gpioset --mode=signal gpiochip0 23=0" "$(cat "$FAKE_LOG")"

# A timer turns lamp off; fan's timer is cancelled by a later plain "on".
gpio on fan 3 >/dev/null; gpio on fan >/dev/null
gpio on lamp 2 >/dev/null
case $(gpio status lamp) in
    "lamp is on and turns off in about "[012]" seconds") echo "ok   timer shows time left" ;;
    *) echo "FAIL timer status: $(gpio status lamp)"; exit 1 ;;
esac
sleep 5
eq "timer turns the switch off" "lamp is off" "$(gpio status lamp)"
eq "plain on cancels the timer" "fan is on until turned off" "$(gpio status fan)"
if FAKE_FAIL=1 gpio off fan >/dev/null 2>&1; then echo "FAIL switch hid an error"; exit 1; fi
echo "ok   switch reports failure"
mkdir "$tmp/reused"; echo "$$ gpiochip0 22=1" > "$tmp/reused/lamp"
eq "switch ignores a reused process number" "lamp has not been set since the last restart" "$(SPIKY_GPIO_STATE="$tmp/reused" gpio status lamp)"

printf 'last gpiochip0 22 in high 0' > "$tmp/pins-no-newline"
eq "last pin without a line break" off "$(SPIKY_PINS="$tmp/pins-no-newline" gpio read last)"

# LED tests use a temporary directory in place of /sys/class/leds.
export SPIKY_LED_ROOT="$tmp/leds" SPIKY_LED_STATE="$tmp/normal"
act="$tmp/leds/ACT"; mkdir -p "$act"
led() { sh skills/spiky-led/scripts/led.sh "$@"; }
state() { echo "$(cat "$act/trigger") $(cat "$act/brightness")"; }
echo 'none mmc0 [actpwr]' > "$act/trigger"; echo 0 > "$act/brightness"
eq "led status, automatic" "LED is automatic (actpwr)" "$(led status)"
led on >/dev/null; eq "led on" "none 1" "$(state)"
# Real sysfs puts brackets round the active trigger; the plain file does not.
echo '[none] mmc0 actpwr' > "$act/trigger"
eq "led status, on" "LED is on" "$(led status)"
led blink 2 >/dev/null; eq "led blink restores" "[none] mmc0 actpwr 1" "$(state)"
led off >/dev/null; eq "led off" 0 "$(cat "$act/brightness")"
led auto >/dev/null; eq "led auto restores trigger" actpwr "$(cat "$act/trigger")"
for bad in "blink 0" "blink 21" "blink x" "blink" "on 1" "bogus"; do
    # shellcheck disable=SC2086
    if led $bad >/dev/null 2>&1; then echo "FAIL led $bad"; exit 1; fi
    echo "ok   led refuses: $bad"
done
echo "all tests passed"
