#!/bin/sh
# Allowlisted GPIO access through the libgpiod command-line tools (v1 or v2).
set -eu

dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
conf=${SPIKY_PINS:-$dir/pins.conf}
HARD_MAX_MS=10000

die() { echo "error: $*" >&2; exit 1; }
usage() { die "usage: gpio.sh list | read NAME | pulse NAME MILLISECONDS"; }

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
*) usage ;;
esac
