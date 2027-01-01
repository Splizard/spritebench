#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

proj=$WORK/spritebench_Odin
rc=0

ODIN=odin bash "$BENCH_SCRIPTS_DIR/odin_bindings.sh" "${ODIN_ROOT:-$(odin root)}" "${GODOT_BIN:-godot}"

case $BENCH_PLATFORM in
    macos)   odinlib=bin/libgdexample.dylib ;;
    windows) odinlib=bin/libgdexample.dll ;;
    *)       odinlib=bin/libgdexample.so ;;
esac
if mode_enabled headless; then
    echo "-- building Odin extension"
    mkdir -p "$proj/bin"
    (cd "$proj" && odin build . -build-mode:shared -o:aggressive -out:"$odinlib") \
        >"$LOGS_DIR/build.odin.log" 2>&1
fi

# The Odin project ships without an export preset; provide one.
[ -f "$proj/export_presets.cfg" ] || cp "$BENCH_ASSETS/odin_export_presets.cfg" "$proj/export_presets.cfg"

godot_import "$proj"

if mode_enabled headless; then
    godot_export_native "$proj" "$WORK/build/odin"
    # The Odin implementation writes the CSV but keeps running; run_native
    # kills it once the output file appears.
    run_native "$NATIVE_BIN" odin odin || rc=1
fi

if mode_enabled android; then
    echo "-- building Odin extension (android arm64)"
    mkdir -p "$proj/bin/android"
    # Odin refuses anything below API level 29 (Android 10), as it uses ELF
    # thread-local storage; the other languages are built for 24.
    if (cd "$proj" && ODIN_ANDROID_NDK="${ANDROID_NDK_ROOT:?}" \
            odin build . -build-mode:shared -o:aggressive \
            -target:linux_arm64 -subtarget:android -minimum-os-version:29 \
            -out:bin/android/libgdexample.so) \
            >"$LOGS_DIR/build.odin-android.log" 2>&1; then
        apk=$WORK/build/odin-android/spritebench.apk
        godot_export "$proj" Android "$apk" && stage_apk odin "$apk" || rc=1
    else
        echo "   FAILED: android build (see $LOGS_DIR/build.odin-android.log)"
        rc=1
    fi
fi

if mode_enabled web; then
    mark_unsupported_web odin "the Odin bindings have no wasm target"
fi

exit $rc
