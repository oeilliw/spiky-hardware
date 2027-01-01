#!/bin/sh
# Runs on the Pi, as the user that runs picoclaw: copies the skills into its workspace.
set -eu
cd "$(dirname "$0")/.."
workspace=${SPIKY_WORKSPACE:-$HOME/.picoclaw/workspace}
[ "$(id -u)" != 0 ] || { echo "Run this as the picoclaw user, without sudo" >&2; exit 1; }
[ -d "$workspace" ] || { echo "No picoclaw workspace at $workspace" >&2; exit 1; }
mkdir -p "$workspace/skills"
for skill in skills/*/; do
    cp -R "${skill%/}" "$workspace/skills/"
    echo "installed $(basename "$skill")"
done
echo "Skills are in $workspace/skills"
