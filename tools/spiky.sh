#!/bin/sh
# Runs on your computer: runs a tool from the Pi's own clone of this project.
# Usage: tools/spiky.sh update | probe | setup-led
set -eu
cd "$(dirname "$0")/.."
[ -f .env ] || { echo "Copy .env.example to .env and set SPIKY_HOST" >&2; exit 1; }
. ./.env
: "${SPIKY_HOST:?set SPIKY_HOST in .env}"
case ${1:-} in
update) run='git pull --ff-only && sh tools/install.sh' ;;
probe) run='sh tools/probe.sh' ;;
setup-led) run='sh tools/setup-led.sh' ;;
*) echo "usage: tools/spiky.sh update | probe | setup-led" >&2; exit 1 ;;
esac
exec ssh -t "$SPIKY_HOST" "cd ~/projects/spiky-hardware && $run"
