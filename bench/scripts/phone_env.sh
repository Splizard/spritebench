#!/usr/bin/env bash
# Sourced from bench/ by build-android.sh and build-ios.sh: the environment
# the phone apps are built in on this computer. Everything is kept in one
# folder, $D, which also stands in for the home folder, so nobody's own Godot,
# Go or Android settings are read or changed.

set -a; . ./versions.env; set +a

BENCH=$PWD
export REAL_HOME=$HOME
D=${SPRITEBENCH_DIR:-$REAL_HOME/.cache/spritebench-phones}
GD=${GD_HOME:-$REAL_HOME/gd}
GODOT=$(readlink -f "$(command -v godot)")
MODCACHE=$(go env GOMODCACHE)
TEMPLATES=$REAL_HOME/.local/share/godot/export_templates/${GODOT_VERSION/-/.}
case $("$GODOT" --headless --version) in
    "${GODOT_VERSION/-/.}"*) ;;
    *) echo "godot here is $("$GODOT" --headless --version), the set wants $GODOT_VERSION" >&2; exit 1 ;;
esac
case $(go env GOVERSION) in
    "go$GO_VERSION") ;;
    *) echo "go here is $(go env GOVERSION), the set wants go$GO_VERSION" >&2; exit 1 ;;
esac
[ -f "$TEMPLATES/android_release.apk" ] || { echo "no Android export template in $TEMPLATES" >&2; exit 1; }

export HOME=$D/home
mkdir -p "$HOME/.config/godot" "$HOME/.local/share/godot/export_templates" \
    "$HOME/.local/share/godot/keystores" "$D/bin" "$D/gd/bin" "$D/gd/lib" "$D/tools" "$D/work" "$D/cache"
ln -sfn "$TEMPLATES" "$HOME/.local/share/godot/export_templates/${GODOT_VERSION/-/.}"
ln -sf "$GODOT" "$D/bin/godot"
ln -sf "$GODOT" "$D/gd/bin/godot"
# gd's own tools, but not its lib folder: a gd of another version, building at
# the same time, writes its Go runtime patch there.
for t in zig lib llvm adb apksigner apktool bundletool android.jar aapt2; do
    ln -sfn "$GD/bin/$t" "$D/gd/bin/$t"
done

# As much of an Android SDK as Godot asks for before it exports, and a key.
SDK=$HOME/Android/Sdk
mkdir -p "$SDK/platform-tools" "$SDK/build-tools/36.1.0" "$SDK/platforms/android-36" "$SDK/cmdline-tools/latest"
touch "$SDK/.gd-faux-sdk"
ln -sf "$GD/bin/adb" "$SDK/platform-tools/adb"
ln -sf "$GD/bin/apksigner" "$SDK/build-tools/36.1.0/apksigner"
[ -e "$D/gd/bin/java" ] || { printf 'java stub' >"$D/gd/bin/java"; chmod +x "$D/gd/bin/java"; }
KEY=$HOME/.local/share/godot/keystores/debug.keystore
[ -f "$KEY" ] || keytool -genkeypair -keystore "$KEY" -storetype JKS -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US" 2>/dev/null
cat >"$HOME/.config/godot/editor_settings-${GODOT_VERSION%-*}.tres" <<TRES
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$SDK"
export/android/java_sdk_path = "$D/gd"
export/android/debug_keystore = "$KEY"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
TRES
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$KEY \
    GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey \
    GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android

# The compilers that need glibc, under their own names.
for t in scons cargo odin; do ln -sf "$BENCH/scripts/glibc_tool.sh" "$D/bin/$t"; done
# On a musl system gd links an editor of its own (from a library of 2.6 GB) to
# export with, and asks ldd which system this is. The Godot that is here runs
# here and does the packaging just as well.
printf '#!/bin/sh\necho "ldd (glibc, says bench/build-android.sh)"\n' >"$D/bin/ldd"
chmod +x "$D/bin/ldd"
export SPRITEBENCH_DIR=$D
export ANDROID_HOME=$D/tools/android-sdk
export ANDROID_NDK_ROOT=$ANDROID_HOME/ndk/$ANDROID_NDK_VERSION
export ODIN_ROOT=$D/tools/odin-linux

export GOMODCACHE=$MODCACHE GOCACHE=$D/cache/gocache GOWORK=off GOTOOLCHAIN=local
export GDPATH=$D/gd
export PATH=$D/bin:$PATH
unset GD_MUSL_GDPATH ANDROID_SERIAL
