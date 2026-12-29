#!/usr/bin/env bash
# Copy the repo to ~/spritebench-phones/repo on the Mac named, for
# build_on_mac.sh. What was built there before is kept, so that a second build
# is quick; sources that changed or went away here do so there too.
set -euo pipefail
cd "$(dirname "$0")/../.."
exec rsync -a --delete --exclude .git --exclude .godot --exclude /bench/results --exclude /results \
    --exclude /csv --exclude /other --exclude '*.gif' --exclude releases --exclude build --exclude bin \
    --exclude target --exclude .build --exclude __pycache__ --exclude .sconsign.dblite --exclude '*.os' --exclude '*.o' --exclude '*.a' \
    --exclude godot-cpp/gen --exclude /bench/.env --exclude /spritebench_swift --exclude /spritebench_go \
    ./ "$1:spritebench-phones/repo/"
