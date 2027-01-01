#!/bin/bash
# Builds phone apps on the Mac that has Xcode, unsigned. Called there by
# build-ios.sh and, for C# on Android, by build-android.sh:
#
#   build_on_mac.sh ios <gdscript|cpp|rust|rustdisengaged|cs|odin> ...
#   build_on_mac.sh android cs
#
# Works in one folder, $SPRITEBENCH_DIR (default ~/spritebench-phones), with
# the repo in repo/ and the tools of fetch_phone_tools.sh in tools/. The two
# Godot editors there keep their settings and templates beside themselves, so
# the ones of the user stay as they are. No certificate, profile or keychain
# is looked at: signing is sign-ios.sh's part. The apps land in out/unsigned.
set -uo pipefail
export PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin
D=${SPRITEBENCH_DIR:-$HOME/spritebench-phones}
. "$D/repo/bench/versions.env"
OUT=$D/out
LOGS=$OUT/logs
mkdir -p "$OUT/unsigned" "$LOGS"
JOBS=$(($(sysctl -n hw.ncpu) - 2))
GODOT=$D/godot/Godot.app/Contents/MacOS/Godot
MONO=$D/godot-mono/Godot_mono.app/Contents/MacOS/Godot
export CARGO_HOME=$D/cache/cargo NUGET_PACKAGES=$D/cache/nuget
export DOTNET_ROOT=$D/tools/dotnet DOTNET_CLI_HOME=$D/cache/dotnet DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1

fail() { echo "   FAILED: $1"; return 1; }

# project <lang>: its folder in the repo
project() {
    case $1 in
        gdscript) echo "$D/repo/spritebench_gdscript" ;;
        cpp)      echo "$D/repo/spritebench_cpp" ;;
        rust|rustdisengaged) echo "$D/repo/spritebench_rust/godot" ;;
        cs)       echo "$D/repo/spritebench_cs" ;;
        odin)     echo "$D/repo/spritebench_Odin" ;;
        *) return 1 ;;
    esac
}
# label <lang>: what its files are called in the results
label() { case $1 in gdscript) echo gds ;; rust) echo rustbalanced ;; *) echo "$1" ;; esac; }

# The editor loads the extension built for the Mac itself when it opens a
# project, and crashes if it is missing; so each language is built twice.
libraries() {
    local lang=$1 p=$2
    case $lang in
    gdscript|cs) ;;
    cpp)
        (cd "$p" && for t in macos ios; do
            scons target=template_release platform=$t arch=arm64 api_version="${GODOT_VERSION%-*}" -j"$JOBS" || exit 1
        done) ;;
    rust|rustdisengaged)
        local features="" t=$D/cache/target-$lang r=$p/../rust
        [ "$lang" = rustdisengaged ] && features="--features disengaged"
        (cd "$r" && export PATH=$D/tools/rust-macos/bin:$PATH CARGO_TARGET_DIR=$t IPHONEOS_DEPLOYMENT_TARGET=15.0 \
            && cargo build --release $features \
            && cargo build --release $features --target aarch64-apple-ios) || return 1
        mkdir -p "$r/target/release" "$r/target/debug" "$p/bin/ios"
        cp "$t/release/librust.dylib" "$r/target/release/"
        cp "$t/release/librust.dylib" "$r/target/debug/"
        cp "$t/aarch64-apple-ios/release/librust.dylib" "$p/bin/ios/" ;;
    odin)
        export ODIN_ROOT=$D/tools/odin-macos
        bash "$D/repo/bench/scripts/odin_bindings.sh" "$ODIN_ROOT" "$GODOT" || return 1
        [ -f "$p/export_presets.cfg" ] || cp "$D/repo/bench/assets/odin_export_presets.cfg" "$p/export_presets.cfg"
        mkdir -p "$p/bin/ios"
        (cd "$p" && "$ODIN_ROOT/odin" build . -build-mode:shared -o:aggressive -out:bin/libgdexample.dylib \
            && "$ODIN_ROOT/odin" build . -build-mode:shared -o:aggressive \
                -target:darwin_arm64 -subtarget:iphone -minimum-os-version:15.0 -out:bin/ios/libgdexample.dylib) ;;
    esac
}

# dotnet_for <project>: have Godot build with the SDK of the set. On a Mac it
# takes /usr/local/share/dotnet before anything in PATH; a global.json is what
# makes that one hand over to another. And a new SDK's first build prints a
# line about workloads that Godot reads as part of the project's framework.
dotnet_for() {
    export PATH=$DOTNET_ROOT:$PATH DOTNET_SKIP_WORKLOAD_INTEGRITY_CHECK=1
    printf '{"sdk": {"version": "%s", "rollForward": "disable", "paths": ["%s"]}}\n' \
        "$DOTNET_VERSION" "$DOTNET_ROOT" >"$1/global.json"
    local dotnet=/usr/local/share/dotnet/dotnet got
    [ -x "$dotnet" ] || dotnet=dotnet
    got=$(cd "$1" && "$dotnet" --version 2>&1)
    [ "$got" = "$DOTNET_VERSION" ] || { fail "Godot would build with .NET SDK $got, not $DOTNET_VERSION"; return 1; }
}

ios() {
    local lang=$1 p l log x app godot=$GODOT
    p=$(project "$lang") || { fail "no iOS recipe for $lang"; return 1; }
    l=$(label "$lang"); log=$LOGS/$l.ios.log; x=$OUT/xc-$l
    echo "==== $lang ===="
    : >"$log"
    rm -rf "$x" "$OUT/unsigned/$l.ipa"; mkdir -p "$x"
    echo "-- extension"
    libraries "$lang" "$p" >>"$log" 2>&1 || { fail "extension (see $log)"; return 1; }
    if [ "$lang" = cs ]; then godot=$MONO; dotnet_for "$p" || return 1; fi
    # Godot will not lay out the project without a team id; this one means
    # nothing. It must stop there: xcodebuild below is told not to sign.
    sed -i '' -e 's/app_store_team_id="[^"]*"/app_store_team_id="0000000000"/' \
        -e 's/export_project_only=false/export_project_only=true/' "$p/export_presets.cfg"
    echo "-- Godot export"
    "$godot" --headless --path "$p" --import >>"$log" 2>&1
    "$godot" --headless --path "$p" --export-release iOS "$x/spritebench.ipa" >>"$log" 2>&1
    [ -f "$x/spritebench.xcodeproj/project.pbxproj" ] || { fail "no Xcode project (see $log)"; return 1; }
    echo "-- xcodebuild, unsigned"
    (cd "$x" && xcodebuild -project spritebench.xcodeproj -scheme spritebench -configuration Release \
        -sdk iphoneos -destination generic/platform=iOS -derivedDataPath "$x/derived" build \
        CODE_SIGNING_ALLOWED=NO BUILD_DIR="$x/build") >>"$log" 2>&1
    app=$x/build/Release-iphoneos/spritebench.app
    [ -d "$app" ] || { fail "no app (see $log)"; return 1; }
    # Signing is done by hand, so what could stop an app from starting is
    # looked at before: every library has to be for the phone's iOS.
    local bin
    for bin in "$app/spritebench" "$app"/Frameworks/*.framework; do
        [ -d "$bin" ] && bin=$bin/$(basename "$bin" .framework)
        [ -f "$bin" ] || continue
        otool -l "$bin" | awk '/minos/ {split($2, v, "."); if (v[1] > 16) exit 1}' \
            || { fail "$(basename "$bin") is for a newer iOS than the phone has"; return 1; }
    done
    mkdir -p "$x/ipa/Payload"
    cp -R "$app" "$x/ipa/Payload/"
    (cd "$x/ipa" && zip -qry "$OUT/unsigned/$l.ipa" Payload) || { fail "zip"; return 1; }
    echo "   built $l.ipa ($(du -h "$OUT/unsigned/$l.ipa" | cut -f1), unsigned)"
}

# C# for Android: only this Mac has the .NET editor. The APK stays unsigned.
android_cs() {
    local p log=$LOGS/cs.android.log sdk=$D/cache/android-sdk apk=$OUT/unsigned/cs.apk
    p=$(project cs)
    echo "==== cs (android) ===="
    # What Godot wants to see before it exports, though signing is all it
    # would use any of it for.
    mkdir -p "$sdk/platform-tools" "$sdk/build-tools/36.1.0" "$sdk/platforms/android-36" "$sdk/cmdline-tools/latest" "$sdk/java/bin"
    local f; for f in platform-tools/adb build-tools/36.1.0/apksigner java/bin/java; do
        printf '#!/bin/sh\nexit 0\n' >"$sdk/$f"; chmod +x "$sdk/$f"
    done
    : >"$sdk/debug.keystore"
    printf '%s\n' '[gd_resource type="EditorSettings" format=3]' '' '[resource]' \
        "export/android/android_sdk_path = \"$sdk\"" "export/android/java_sdk_path = \"$sdk/java\"" \
        "export/android/debug_keystore = \"$sdk/debug.keystore\"" \
        'export/android/debug_keystore_user = "none"' 'export/android/debug_keystore_pass = "none"' \
        >"$D/godot-mono/editor_data/editor_settings-${GODOT_VERSION%-*}.tres"
    sed -i '' 's/package\/signed=true/package\/signed=false/' "$p/export_presets.cfg"
    rm -f "$apk"
    dotnet_for "$p" || return 1
    "$MONO" --headless --path "$p" --import >"$log" 2>&1
    "$MONO" --headless --path "$p" --export-release Android "$apk" >>"$log" 2>&1
    [ -f "$apk" ] || { fail "no APK (see $log)"; return 1; }
    echo "   built cs.apk (unsigned)"
}

rc=0
case ${1:-} in
    ios)     shift; for lang in "$@"; do (ios "$lang") || rc=1; done ;;
    android) (android_cs) || rc=1 ;;
    *) sed -n '2,/^set /s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
exit $rc
