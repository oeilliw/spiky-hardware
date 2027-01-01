#!/bin/sh
# Allowlisted GPIO access through the libgpiod command-line tools (v1 or v2).
set -eu

dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
conf=${SPIKY_PINS:-$dir/pins.conf}
state=${SPIKY_GPIO_STATE:-$dir/.state}
HARD_MAX_MS=10000
MAX_ON_SECONDS=86400

die() { echo "error: $*" >&2; exit 1; }
usage() { die "usage: gpio.sh list | read NAME | pulse NAME MILLISECONDS | on NAME [SECONDS] | off NAME | status NAME"; }

is_number() {
    case $1 in ''|*[!0-9]*|0?*|??????*) return 1 ;; esac
}

find_pin() {
    while read -r name chip line mode active max_ms _ || [ -n "$name" ]; do
        case $name in ''|\#*) continue ;; esac
        [ "$name" = "$1" ] || continue
        is_number "$line" || die "bad line number for $name in pins.conf"
        is_number "$max_ms" || die "bad max_ms for $name in pins.conf"
        case $active in high|low) ;; *) die "active must be high or low for $name" ;; esac
        return 0
    done < "$conf"
    die "pin '$1' is not in pins.conf"
}

need_tool() {
    command -v "$1" >/dev/null 2>&1 || die "$1 not found; install the libgpiod tools"
    case $("$1" --version | head -n 1) in
        *v1.*) api=1 ;;
        *v2.*) api=2 ;;
        *) die "unsupported libgpiod version" ;;
    esac
}

# drive VALUE MILLISECONDS
drive() {
    if [ "$api" = 1 ]; then
        gpioset --mode=time --sec=$(($2 / 1000)) --usec=$(($2 % 1000 * 1000)) \
            "$chip" "$line=$1"
    else
        gpioset --chip "$chip" --hold-period "${2}ms" --toggle 0 "$line=$1"
    fi
}

# A pin is only guaranteed to keep its level while a gpioset process holds it, so
# on and off leave one running. Its details are saved in $state/NAME.

# Succeeds if our saved gpioset is still running; sets pid and held.
holder() {
    pid='' held=''
    [ -s "$state/$name" ] || return 1
    read -r pid held < "$state/$name" || return 1
    is_pid "$pid" && [ -r "/proc/$pid/cmdline" ] || return 1
    # Guard against the number now belonging to some other program.
    case "$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)" in
        *gpioset*" ${held% *} ${held#* } "*) ;;
        *) return 1 ;;
    esac
}

is_pid() { case $1 in ''|0*|*[!0-9]*) return 1 ;; esac; }

# hold VALUE: keep the pin at VALUE until the next on, off or restart
hold() {
    if holder; then
        [ "$held" != "$chip $line=$1" ] || return 0
        kill "$pid" 2>/dev/null || true
        tries=0
        while holder; do
            tries=$((tries + 1))
            [ "$tries" -le 30 ] || die "could not release $name"
            sleep 0.1
        done
    fi
    mkdir -p "$state"
    if [ "$api" = 1 ]; then set -- "$1" --mode=signal "$chip"
    else set -- "$1" --chip "$chip"; fi
    value=$1; shift
    setsid gpioset "$@" "$line=$value" </dev/null >/dev/null 2>"$state/$name.log" &
    echo "$! $chip $line=$value" > "$state/$name"
    # gpioset exits at once if it cannot take the pin.
    sleep 1
    holder || die "could not set $name: $(cat "$state/$name.log")"
}

uptime_seconds() { cut -d. -f1 /proc/uptime; }

# off_after SECONDS: turn the pin off later, unless another on or off comes first.
# $state/NAME.timer identifies the current timer; older ones see it changed and stop.
off_after() {
    token="$(($(uptime_seconds) + $1)) $$"
    echo "$token" > "$state/$name.timer"
    # shellcheck disable=SC2016
    setsid sh -c 'sleep "$1"
        [ "$(cat "$2" 2>/dev/null)" = "$3" ] && exec sh "$4" off "$5"' timer \
        "$1" "$state/$name.timer" "$token" "$dir/scripts/gpio.sh" "$name" \
        </dev/null >/dev/null 2>&1 &
}

[ -r "$conf" ] || die "cannot read $conf"

case ${1:-} in
list)
    [ $# -eq 1 ] || usage
    awk '!/^[ \t]*(#|$)/ { print $1, "mode=" $4, "max_ms=" $6; n++ }
         END { if (!n) print "no pins configured" }' "$conf"
    ;;
read)
    [ $# -eq 2 ] || usage
    find_pin "$2"
    [ "$mode" = in ] || die "$name is not an input"
    need_tool gpioget
    if [ "$api" = 1 ]; then
        value=$(gpioget "$chip" "$line")
    else
        value=$(gpioget --chip "$chip" --numeric "$line")
    fi
    case $active:$value in
        high:1|low:0) echo on ;;
        high:0|low:1) echo off ;;
        *) die "unexpected value '$value'" ;;
    esac
    ;;
pulse)
    [ $# -eq 3 ] || usage
    is_number "$3" && [ "$3" -gt 0 ] || die "duration must be a whole number of milliseconds"
    find_pin "$2"
    [ "$mode" = out ] || die "$name is not an output"
    [ "$3" -le "$max_ms" ] && [ "$3" -le "$HARD_MAX_MS" ] ||
        die "$3 ms is over the limit for $name"
    need_tool gpioset
    if [ "$active" = high ]; then on=1 off=0; else on=0 off=1; fi
    trap 'drive "$off" 10' EXIT
    trap 'exit 1' HUP INT TERM
    drive "$on" "$3"
    trap - EXIT
    drive "$off" 10
    echo "pulsed $name for $3 ms"
    ;;
on|off|status)
    seconds=
    if [ "$1" = on ] && [ $# -eq 3 ]; then
        seconds=$3
        is_number "$seconds" && [ "$seconds" -gt 0 ] && [ "$seconds" -le "$MAX_ON_SECONDS" ] ||
            die "time must be 1 to $MAX_ON_SECONDS whole seconds"
    else
        [ $# -eq 2 ] || usage
    fi
    find_pin "$2"
    [ "$mode" = switch ] || die "$name is not a switch"
    if [ "$active" = high ]; then on=1 off=0; else on=0 off=1; fi
    if [ "$1" = status ]; then
        if ! holder; then echo "$name has not been set since the last restart"
        elif [ "$held" = "$chip $line=$on" ]; then
            if [ -s "$state/$name.timer" ]; then
                read -r end _ < "$state/$name.timer"
                left=$((end - $(uptime_seconds)))
                # Allow a few seconds for the switch-off itself.
                if [ "$left" -ge -5 ]; then
                    [ "$left" -ge 0 ] || left=0
                    echo "$name is on and turns off in about $left seconds"
                else echo "$name is still on: its timer failed, so turn it off"; fi
            else echo "$name is on until turned off"; fi
        elif [ "$held" = "$chip $line=$off" ]; then echo "$name is off"
        else echo "$name has changed in pins.conf; turn it on or off again"; fi
        exit
    fi
    need_tool gpioset
    rm -f "$state/$name.timer"
    if [ "$1" = off ]; then hold "$off"; echo "$name is off"
    else
        hold "$on"
        if [ -n "$seconds" ]; then
            off_after "$seconds"
            echo "$name is on and turns off in $seconds seconds"
        else echo "$name is on until turned off"; fi
    fi
    ;;
*) usage ;;
esac
