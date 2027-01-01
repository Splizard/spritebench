#!/usr/bin/env bash
# Stands in for scons, cargo and odin (build-android.sh links it under those
# names) and runs the real one, from the benchmark's own folder, in a plain
# Debian image: they and the Android NDK are built for glibc, which not every
# Linux has. The folder has the same path inside, so paths need no change.
set -euo pipefail
D=${SPRITEBENCH_DIR:?}
IMAGE=${SPRITEBENCH_GLIBC_IMAGE:-docker.io/library/golang:1.27}

case $(basename "$0") in
    scons) run=(python3 -m SCons) ;;
    cargo) run=("$D/tools/rust-linux/bin/cargo") ;;
    odin)  run=("$D/tools/odin-linux/odin") ;;
    *) echo "glibc_tool.sh: call it as scons, cargo or odin" >&2; exit 1 ;;
esac

env=()
for v in ANDROID_HOME ANDROID_NDK_ROOT ODIN_ROOT ODIN_ANDROID_NDK CARGO_TARGET_DIR \
         CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER; do
    [ -n "${!v:-}" ] && env+=(-e "$v=${!v}")
done
# Odin links its own programs (the bindings' parsers) with clang, which the
# image does not have; gcc does as well. Android's own clang is not touched.
path=$D/tools/rust-linux/bin
if [ "$(basename "$0")" = odin ]; then
    path=$D/cache/linkbin
    mkdir -p "$path"
    printf '#!/bin/sh\nexec gcc "$@"\n' >"$path/clang"
    chmod +x "$path/clang"
fi
# Cargo fetches the crates of Cargo.toml; nothing else needs the network.
net=none
[ "$(basename "$0")" = cargo ] && net=host

# podman keeps its images in the home folder, the real one: with the build's
# stand-in it would download the image again into that.
HOME=${REAL_HOME:-$HOME} exec podman run --rm --pull never --network "$net" -v "$D:$D" -w "$PWD" \
    -e HOME="$D/home" -e CARGO_HOME="$D/cache/cargo" -e PYTHONPATH="$D/tools/scons" \
    -e PATH="$path:/usr/local/bin:/usr/bin:/bin" \
    "${env[@]}" "$IMAGE" "${run[@]}" "$@"
