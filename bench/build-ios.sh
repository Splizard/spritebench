#!/usr/bin/env bash
# Build the iPhone apps, unsigned:
#
#   ./bench/build-ios.sh --name <run-name> [--langs "gdscript cpp ..."]
#
# Go is built on this computer (gd needs no Mac for it), everything else on the
# Mac that has Xcode. All of them are then collected on that Mac, in
# ~/spritebench-phones/out/unsigned, for sign-ios.sh. The logs come back to
# bench/results/<run-name>/logs. No certificate or keychain is used here.
set -euo pipefail
cd "$(dirname "$0")"

BUILD_HOST=${SPRITEBENCH_XCODE_HOST:-mac-mini}
LANGS="gdscript cpp rust rustdisengaged go cs odin"
RUN_NAME=""
while [ $# -gt 0 ]; do
    case "$1" in
        --langs) LANGS=$2; shift 2 ;;
        --name)  RUN_NAME=$2; shift 2 ;;
        --host)  BUILD_HOST=$2; shift 2 ;;
        *) sed -n '2,/^set /s/^# \{0,1\}//p' "$0"; exit 1 ;;
    esac
done
[ -n "$RUN_NAME" ] || { echo "give the results folder a name: --name <run-name>" >&2; exit 1; }
SSH=(ssh -o BatchMode=yes "$BUILD_HOST")
OUT=$PWD/results/$RUN_NAME
mkdir -p "$OUT/logs"
rc=0

mac_langs=$(tr ' ' '\n' <<<"$LANGS" | grep -vx go | tr '\n' ' ' || true)
if [ -n "${mac_langs// /}" ]; then
    echo "== syncing the repo to $BUILD_HOST =="
    ./scripts/sync_to_mac.sh "$BUILD_HOST"
    "${SSH[@]}" "nice bash spritebench-phones/repo/bench/scripts/build_on_mac.sh ios $mac_langs" || rc=1
    "${SSH[@]}" 'cd spritebench-phones/out/logs && tar -cf - *.ios.log' | tar -xf - -C "$OUT/logs"
fi

if [[ " $LANGS " == *" go "* ]]; then
    echo "== building Go here =="
    (. scripts/phone_env.sh
     REPO=$(cd .. && pwd) WORK=$D/work BENCH_CACHE=$D/cache RESULTS_DIR=$OUT \
        BENCH_LANGS=go BENCH_MODES=ios BENCH_SKIP_PREBUILD=1 BENCH_SKIP_PLOT=1 \
        nice bash scripts/entrypoint.sh) || rc=1
    [ -f "$OUT/ipas/graphicsgd.ipa" ] \
        && "${SSH[@]}" 'mkdir -p spritebench-phones/out/unsigned && cat >spritebench-phones/out/unsigned/graphicsgd.ipa' <"$OUT/ipas/graphicsgd.ipa"
fi

echo "== unsigned apps on $BUILD_HOST =="
"${SSH[@]}" 'ls -l spritebench-phones/out/unsigned'
exit $rc
