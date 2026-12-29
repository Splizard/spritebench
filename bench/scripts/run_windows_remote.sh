#!/usr/bin/env bash
# Runs ON the Windows machine inside git-bash, invoked by run-windows.sh
# (via a generated .cmd launcher that sets BENCH_RUN_NAME/BENCH_LANGS).
# Installs the tool set named in bench/versions.env if it is not there yet,
# puts exactly those versions on PATH and hands off to the shared entrypoint
# with BENCH_PLATFORM=windows.
set -uo pipefail

ROOT=$(cygpath -u "$USERPROFILE")/spritebench-bench
export REPO=$ROOT/repo
set -a; . "$REPO/bench/versions.env"; set +a
S=$ROOT/sets/$SET
LOCAL=$(cygpath -u "$LOCALAPPDATA")

bash "$REPO/bench/scripts/setup_windows_set.sh" || exit 1

# Swift's compiled package manifests and plugins find the runtime DLLs through
# PATH, and the user PATH lists an older runtime first. With the wrong ones
# they die with 0xC0000139 (entry point not found), which SwiftPM reports only
# as "Missing or empty JSON output from manifest compilation". So the runtime
# of the same version goes on PATH too, and SDKROOT is not left to whichever
# Swift was installed last.
swift=$LOCAL/Programs/Swift
export SDKROOT="$(cygpath -w "$swift/Platforms/$SWIFT_VERSION/Windows.platform/Developer/SDKs/Windows.sdk")"
# The rustup proxies in ~/.cargo/bin are symlinks that fail with "Permission
# denied" here, so the real toolchain is used.
rust=$HOME/.rustup/toolchains/$RUST_VERSION-x86_64-pc-windows-msvc/bin
# Python + scons live wherever setup_windows.ps1 found the real python
# (the WindowsApps store stub shadows it on PATH).
python=$(cygpath -u "$(dirname "$(tr -d '\r' <"$ROOT/python-path.txt")")")
# mingw gcc for cgo. gd only looks for zig when CC is unset.
mingw=$ROOT/mingw64/bin
export CC=gcc

dirs=("$S/bin" "$S/go/bin" "$S/odin" "$S/dotnet" "$rust"
      "$swift/Toolchains/$SWIFT_VERSION+Asserts/usr/bin" "$swift/Runtimes/$SWIFT_VERSION/usr/bin"
      "$mingw" "$python" "$python/Scripts")
path=
for d in "${dirs[@]}"; do
    [ -d "$d" ] || { echo "missing: $d (first time on this machine? run-windows.sh --setup)" >&2; exit 1; }
    path=$path$d:
done
export PATH=$path$PATH
unset ODIN_ROOT GOROOT
export GOTOOLCHAIN=local # never a downloaded Go: fastcb cannot patch that

# godot-cpp v10 has to be told the API version: 4.8 for 4.8-stable or 4.8.1.
export GODOT_API=$(cut -d. -f1,2 <<<"${GODOT_VERSION%%-*}")

export BENCH_PLATFORM=windows
export BENCH_MODES=headless
export BENCH_SKIP_PLOT=1
export WORK=$S/work
export BENCH_CACHE=$S/cache
export GODOT_CPP_CACHE=$S/godot-cpp
export RESULTS_DIR=$ROOT/results/${BENCH_RUN_NAME:?BENCH_RUN_NAME not set}

echo "== tool set $SET =="
godot --version; godot-mono --version; go version; rustc --version
odin version; swift --version 2>/dev/null | head -1; echo ".NET SDK $(dotnet --version)"
echo "godot-cpp $(git -C "$S/godot-cpp" rev-parse HEAD)"

exec bash "$REPO/bench/scripts/entrypoint.sh"
