#!/usr/bin/env bash
# Build the Android APKs on this computer, without the benchmark container:
#
#   ./bench/build-android.sh --name <run-name> [--langs "gdscript cpp ..."]
#
# The APKs land in bench/results/<run-name>/apks, where run-android.sh
# --built picks them up. Everything else this writes goes into one
# folder (SPRITEBENCH_DIR, default ~/.cache/spritebench-phones), see
# scripts/phone_env.sh.
#
# What it takes from the computer: Godot of the version in versions.env with
# its export templates, Go, podman, and gd's zig, adb and apksigner (~/gd).
# The rest (Rust, the Android NDK, Odin and its bindings) is put into that
# folder by scripts/fetch_phone_tools.sh. Those tools are built for glibc; so
# that this also works on a musl system they run in a plain image, see
# scripts/glibc_tool.sh. C# is built on the Mac that has Godot's .NET editor
# (build_on_mac.sh) and signed here.
set -euo pipefail
cd "$(dirname "$0")"

LANGS="gdscript cpp rust go cs odin"
RUN_NAME=""
while [ $# -gt 0 ]; do
    case "$1" in
        --langs) LANGS=$2; shift 2 ;;
        --name)  RUN_NAME=$2; shift 2 ;;
        *) sed -n '2,/^set /s/^# \{0,1\}//p' "$0"; exit 1 ;;
    esac
done
[ -n "$RUN_NAME" ] || { echo "give the results folder a name: --name <run-name>" >&2; exit 1; }

. scripts/phone_env.sh

export REPO=$(cd .. && pwd) WORK=$D/work BENCH_CACHE=$D/cache
export GODOT_CPP_CACHE=$REPO/spritebench_cpp/godot-cpp
export RESULTS_DIR=$BENCH/results/$RUN_NAME
here=$(tr ' ' '\n' <<<"$LANGS" | grep -vx cs | tr '\n' ' ' || true)
export BENCH_LANGS=$here BENCH_MODES=android BENCH_SKIP_PREBUILD=1 BENCH_SKIP_PLOT=1
rc=0
if [ -n "${here// /}" ]; then nice -n 10 bash scripts/entrypoint.sh || rc=1; fi

if [[ " $LANGS " == *" cs "* ]]; then
    host=${SPRITEBENCH_XCODE_HOST:-mac-mini}
    echo "== C# on $host =="
    mkdir -p "$RESULTS_DIR/apks" "$RESULTS_DIR/logs"
    # ssh and rsync want the real home folder, not the build's
    export HOME=$REAL_HOME
    ./scripts/sync_to_mac.sh "$host"
    ssh -n -o BatchMode=yes "$host" 'nice bash spritebench-phones/repo/bench/scripts/build_on_mac.sh android cs' || rc=1
    scp -q "$host:spritebench-phones/out/logs/cs.android.log" "$RESULTS_DIR/logs/" || true
    if scp -q "$host:spritebench-phones/out/unsigned/cs.apk" "$D/cache/cs.apk"; then
        "$GDPATH/bin/apksigner" sign --ks "$KEY" --ks-key-alias androiddebugkey --ks-pass pass:android \
            --key-pass pass:android --out "$RESULTS_DIR/apks/cs.apk" "$D/cache/cs.apk" >"$RESULTS_DIR/logs/sign.cs.log" 2>&1 \
            && echo "   signed cs.apk" || rc=1
    fi
fi
exit $rc
