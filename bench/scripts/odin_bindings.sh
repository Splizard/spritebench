#!/usr/bin/env bash
# Puts Toxin, the Godot bindings for Odin, where Odin looks for it and has it
# make the files it generates from Godot's API, for the Godot in use:
#
#   odin_bindings.sh <odin-root> <godot>
#
# The commit comes from versions.env. Returns at once when all is there.
# ODIN names another odin than the one in the root (a wrapper).
set -euo pipefail
. "$(dirname "$0")/../versions.env"
root=$1 godot=$2 odin=${ODIN:-$1/odin}
t=$root/shared/Toxin
want="$TOXIN_COMMIT for Godot $("$godot" --headless --version | head -1)"
[ "$(cat "$t/.made-for" 2>/dev/null)" = "$want" ] && exit 0

echo "-- Odin bindings: Toxin $want"
# Before December 2026 shared/Toxin was only a part of Toxin, without .git.
if [ ! -d "$t/.git" ] || [ "$(git -C "$t" rev-parse HEAD)" != "$TOXIN_COMMIT" ]; then
    rm -rf "$t.part"
    git clone -q https://github.com/Ferinzz/Toxin "$t.part"
    git -C "$t.part" checkout -q "$TOXIN_COMMIT"
    rm -rf "$t"
    mv "$t.part" "$t"
fi
cd "$t"
rm -rf GD_Classes Toxin/classes .made-for
"$godot" --headless --dump-extension-api >api.log 2>&1 || true
[ -s extension_api.json ] || { echo "Godot wrote no extension_api.json" >&2; cat api.log >&2; exit 1; }
# They keep every file open that they write, over a thousand; macOS allows 256.
ulimit -n 4096 2>/dev/null || true
for p in classes_parser wrapper_parser; do
    "$odin" run "$p" >"$p.log" 2>&1 || { tail -20 "$p.log" >&2; exit 1; }
done
# The parsers do not fail when they could not write.
for d in GD_Classes Toxin/classes; do
    n=$(find "$d" -name '*.odin' | wc -l)
    [ "$n" -gt 900 ] || { echo "only $n files in $d" >&2; exit 1; }
done
echo "$want" >.made-for
