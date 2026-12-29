#!/usr/bin/env bash
# Runs ON the Windows machine inside git-bash, invoked by run-windows.sh
# (via a generated .cmd launcher that sets BENCH_RUN_NAME/BENCH_LANGS).
# Resolves the provisioned toolchains into PATH and hands off to the shared
# entrypoint with BENCH_PLATFORM=windows.
set -uo pipefail

ROOT=$(cygpath -u "$USERPROFILE")/spritebench-bench

# Python + scons live wherever setup_windows.ps1 found the real python
# (the WindowsApps store stub shadows it on PATH).
pyexe=$(tr -d '\r' <"$ROOT/python-path.txt" 2>/dev/null || true)
pydir=""
[ -n "$pyexe" ] && pydir=$(cygpath -u "$(dirname "$pyexe")")

# Latest installed Swift toolchain, if any.
swiftbin=$(ls -d "$(cygpath -u "$LOCALAPPDATA")/Programs/Swift/Toolchains/"*/usr/bin 2>/dev/null | sort | tail -1)

# mingw gcc for cgo (the Go graphics.gd build). $ROOT is already a unix path.
mingw=""
[ -x "$ROOT/mingw64/bin/gcc.exe" ] && mingw="$ROOT/mingw64/bin"
# gd only needs zig for a Windows build when CC is unset (native builds use
# the system C compiler); exporting CC keeps it off the zig version check.
[ -n "$mingw" ] && export CC=gcc

# gd looks up `godot` and checks its version; $ROOT/bin only has an
# extensionless `godot` shim. Give bench_go a dir whose `godot.exe` is
# the 4.8 editor, via its GODOT_NEXT_PATH_DIR hook. It must be a real
# .exe: Go's exec.LookPath on Windows only finds PATHEXT extensions, so
# an extensionless shell shim is invisible to it.
if [ -f "$ROOT/godot/godot/Godot_v4.8-stable_win64.exe" ]; then
    mkdir -p "$ROOT/go-godot-shim"
    cp -n "$ROOT/godot/godot/Godot_v4.8-stable_win64.exe" "$ROOT/go-godot-shim/godot.exe"
    export GODOT_NEXT_PATH_DIR="$ROOT/go-godot-shim"
fi

# The rustup proxies in ~/.cargo/bin are symlinks that fail with "Permission
# denied" here, so use the real toolchain binaries first (cargo finds rustc
# through PATH). No rust-toolchain pin exists in spritebench_rust, and
# `cargo +nightly` is only used by the web branch, not headless windows.
rustbin="$HOME/.rustup/toolchains/stable-x86_64-pc-windows-msvc/bin"
[ -x "$rustbin/cargo.exe" ] && [ -x "$rustbin/rustc.exe" ] || rustbin=""

export PATH="$ROOT/bin:$ROOT/odin${mingw:+:$mingw}${pydir:+:$pydir:$pydir/Scripts}${swiftbin:+:$swiftbin}${rustbin:+:$rustbin}:$HOME/.cargo/bin:$(cygpath -u "$LOCALAPPDATA")/Microsoft/WinGet/Links:$PATH"

export BENCH_PLATFORM=windows
export BENCH_MODES=headless
export BENCH_SKIP_PLOT=1
export REPO=$ROOT/repo
export WORK=$ROOT/work
export BENCH_CACHE=$ROOT/cache
export GODOT_CPP_CACHE=$ROOT/cache/godot-cpp
export RESULTS_DIR=$ROOT/results/${BENCH_RUN_NAME:?BENCH_RUN_NAME not set}


# Latest-version set, provisioned side by side under $ROOT/latest (see
# bench/scripts/setup_windows_latest.sh): Godot 4.8, Go 1.27.5, Rust
# 1.101.0, Odin dev-2026-12a, Swift 6.4.4, .NET 10.0.405. Selected with
# BENCH_LATEST=1 (run-windows.sh --latest); the default paths above are
# untouched.
if [ "${BENCH_LATEST:-}" = 1 ]; then
    L=$ROOT/latest
    lrust="$HOME/.rustup/toolchains/1.101.0-x86_64-pc-windows-msvc/bin"
    for f in "$L/bin/godot" "$L/bin/godot-mono" "$L/go-godot-shim/godot.exe" \
             "$L/go/go/bin/go.exe" "$L/odin-x/dist/odin.exe" "$L/dotnet/dotnet.exe" \
             "$lrust/cargo.exe" "$lrust/rustc.exe"; do
        [ -f "$f" ] || { echo "BENCH_LATEST: missing $f" >&2; exit 1; }
    done
    export PATH="$L/bin:$L/odin-x/dist:$L/go/go/bin:$L/dotnet:$lrust:$PATH"
    export GOTOOLCHAIN=local   # also skips bench_go.sh's ~/sdk override
    export GODOT_NEXT_PATH_DIR="$L/go-godot-shim"
    unset ODIN_ROOT GOROOT
    # Swift finds its runtime DLLs through PATH, and the user PATH lists the
    # older 6.3.3 runtime first. SwiftPM compiles Package.swift to an exe and
    # runs it; with the wrong DLLs that exe dies with 0xC0000139 (entry point
    # not found), reported only as "Missing or empty JSON output from
    # manifest compilation". Put the runtime of the same version first.
    lswift="$(cygpath -u "$LOCALAPPDATA")/Programs/Swift"
    export PATH="$lswift/Toolchains/6.4.4+Asserts/usr/bin:$lswift/Runtimes/6.4.4/usr/bin:$PATH"
    export SDKROOT="$(cygpath -w "$lswift/Platforms/6.4.4/Windows.platform/Developer/SDKs/Windows.sdk")"
    export WORK=$ROOT/work-latest BENCH_CACHE=$ROOT/cache-latest
    export GODOT_CPP_CACHE=$L/cache/godot-cpp
    echo "== BENCH_LATEST"
    godot --version; godot-mono --version; go version; rustc --version
    odin version; swift --version | head -1; dotnet --version
fi

exec bash "$ROOT/repo/bench/scripts/entrypoint.sh"
