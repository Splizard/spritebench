#!/usr/bin/env bash
# Downloads what the phone builds need and unpacks it into one folder; installs
# nothing outside of it and needs no admin rights. Run it with
#   android   on the Linux computer: Rust, the Android NDK, Odin
#   ios       on the Mac with Xcode: Rust, Odin, Godot .NET, the .NET SDK
# Versions come from versions.env. What is there already is left alone.
set -euo pipefail
D=${SPRITEBENCH_DIR:-$HOME/.cache/spritebench-phones}
. "$(dirname "$0")/../versions.env"
T=$D/tools
DL=$D/dl
mkdir -p "$T" "$DL"

# fetch <url> [<sha256|sha512|sha1> <sum>]: into $DL, checked; prints the path
fetch() {
    local file=$DL/${1##*/} got
    if [ ! -f "$file" ]; then
        echo "-- downloading ${1##*/}" >&2
        curl -fsSL --retry 3 -o "$file.part" "$1"
        mv "$file.part" "$file"
    fi
    if [ -n "${3:-}" ]; then
        got=$(shasum -a "${2#sha}" "$file" 2>/dev/null || "${2}sum" "$file")
        [ "${got%% *}" = "$3" ] || { echo "checksum mismatch: $file" >&2; return 1; }
    fi
    echo "$file"
}

# github_sum <repo> <tag> <file>: the sha256 GitHub publishes for a release file
github_sum() {
    curl -fsSL "https://api.github.com/repos/$1/releases/tags/$2" | python3 -I -c '
import json, sys
print(*[a["digest"].split(":")[1] for a in json.load(sys.stdin)["assets"] if a["name"] == sys.argv[1]])' "$3"
}

# rust <host> <target>...: rustc, cargo and the standard libraries, without
# rustup, so that no toolchain of the user's is touched
rust() {
    local dir=$T/$1 host=$2 part f sum; shift 2
    [ -x "$dir/bin/cargo" ] && return 0
    rm -rf "$dir.part"
    for part in rustc cargo rust-std; do set -- "$@" "$part-$RUST_VERSION-$host"; done
    for f in "$@"; do
        case $f in *-"$RUST_VERSION"-*) ;; *) f=rust-std-$RUST_VERSION-$f ;; esac
        sum=$(curl -fsSL "https://static.rust-lang.org/dist/$f.tar.xz.sha256")
        f=$(fetch "https://static.rust-lang.org/dist/$f.tar.xz" sha256 "${sum%% *}")
        rm -rf "$DL/rust-unpacked"; mkdir "$DL/rust-unpacked"
        tar -xJf "$f" -C "$DL/rust-unpacked"
        bash "$DL"/rust-unpacked/*/install.sh --prefix="$dir.part" --disable-ldconfig >/dev/null
    done
    rm -rf "$DL/rust-unpacked"
    mv "$dir.part" "$dir"
}

# odin <dir> <tar>: the compiler, with the bindings where it looks for them
odin() {
    local dir=$T/$1 src
    [ -x "$dir/odin" ] && return 0
    src=$(fetch "https://github.com/odin-lang/Odin/releases/download/$ODIN_VERSION/$2" \
        sha256 "$(github_sum odin-lang/Odin "$ODIN_VERSION" "$2")")
    rm -rf "$dir.part"; mkdir -p "$dir.part"
    tar -xzf "$src" -C "$dir.part"
    src=$(dirname "$(find "$dir.part" -maxdepth 3 -name odin -type f | head -1)")
    clone_at https://github.com/Ferinzz/Toxin "$TOXIN_COMMIT" "$DL/toxin"
    clone_at https://github.com/Ferinzz/Godot_Odin_Binds "$GD_CLASSES_COMMIT" "$DL/godot-odin-binds"
    mkdir -p "$src/shared"
    cp -R "$DL/toxin/Toxin" "$DL/toxin/GDWrapper" "$src/shared/"
    cp -R "$DL/godot-odin-binds" "$src/shared/Godot_Odin_Binds"
    mv "$src" "$dir"
    rm -rf "$dir.part"
}

clone_at() {
    [ -d "$3" ] && return 0
    echo "-- ${1##*/} at $2"
    rm -rf "$3.part"
    git clone -q "$1" "$3.part"
    git -C "$3.part" checkout -q "$2"
    mv "$3.part" "$3"
}

case ${1:-} in
android)
    rust rust-linux x86_64-unknown-linux-gnu aarch64-linux-android
    odin odin-linux "$ODIN_LINUX_TAR"
    ndk=$T/android-sdk/ndk/$ANDROID_NDK_VERSION
    if [ ! -d "$ndk" ]; then
        # Google publishes no checksum file; the zip checks itself.
        zip=$(fetch "https://dl.google.com/android/repository/$ANDROID_NDK_ZIP")
        rm -rf "$ndk.part"; mkdir -p "$ndk.part"
        unzip -q "$zip" -d "$ndk.part"
        mv "$ndk.part"/android-ndk-* "$ndk"
        rmdir "$ndk.part"
        grep -q "$ANDROID_NDK_VERSION" "$ndk/source.properties" \
            || { echo "$ANDROID_NDK_ZIP is not NDK $ANDROID_NDK_VERSION" >&2; exit 1; }
    fi ;;
ios)
    rust rust-macos aarch64-apple-darwin aarch64-apple-ios
    odin odin-macos "$ODIN_MACOS_TAR"
    if [ ! -x "$T/dotnet/dotnet" ]; then
        f=dotnet-sdk-$DOTNET_VERSION-osx-arm64.tar.gz
        sum=$(curl -fsSL "https://builds.dotnet.microsoft.com/dotnet/release-metadata/${DOTNET_VERSION%.*}/releases.json" | python3 -I -c '
import json, sys
print(next(f["hash"] for r in json.load(sys.stdin)["releases"] for s in r.get("sdks", []) if s["version"] == sys.argv[1]
           for f in s["files"] if f["url"].endswith("/" + sys.argv[2])))' "$DOTNET_VERSION" "$f")
        f=$(fetch "https://builds.dotnet.microsoft.com/dotnet/Sdk/$DOTNET_VERSION/$f" sha512 "$sum")
        rm -rf "$T/dotnet.part"; mkdir "$T/dotnet.part"
        tar -xzf "$f" -C "$T/dotnet.part"
        mv "$T/dotnet.part" "$T/dotnet"
    fi
    gh=https://github.com/godotengine/godot/releases/download/$GODOT_VERSION
    if [ ! -d "$D/godot-mono/Godot_mono.app" ]; then
        f=Godot_v${GODOT_VERSION}_mono_macos.arm64.zip
        f=$(fetch "$gh/$f" sha256 "$(github_sum godotengine/godot "$GODOT_VERSION" "$f")")
        mkdir -p "$D/godot-mono"
        unzip -q -o "$f" -d "$D/godot-mono"
        touch "$D/godot-mono/._sc_"  # settings and templates beside the app
    fi
    # Two files out of an archive of 1.2 GB: read only those.
    templates=$D/godot-mono/editor_data/export_templates/${GODOT_VERSION/-/.}.mono
    if [ ! -f "$templates/ios.zip" ]; then
        mkdir -p "$templates"
        python3 -I "$(dirname "$0")/fetch_from_zip.py" \
            "$gh/Godot_v${GODOT_VERSION}_mono_export_templates.tpz" "$templates" \
            templates/version.txt templates/icudt_godot.dat templates/android_release.apk templates/ios.zip
    fi ;;
*)  sed -n '2,/^set /s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
echo "== phone tools (${1}) are in $D =="
