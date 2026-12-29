#!/usr/bin/env bash
# Installs the tools named in bench/versions.env into their own folder on the
# Windows machine: $ROOT/sets/$SET. Runs inside git-bash, called by
# run_windows_remote.sh before every run; returns at once when the set is
# already there. Needs no admin rights and replaces nothing. Three things are
# shared by Windows itself and so land beside older versions instead of in the
# set: Swift (its own installer), the Rust toolchain (rustup) and Godot's
# export templates (%APPDATA%).
#
# What every version needs (Visual Studio Build Tools, rustup, python with
# scons, mingw) comes from setup_windows.ps1, once per machine.
set -euo pipefail

ROOT=$(cygpath -u "$USERPROFILE")/spritebench-bench
VERSIONS=$ROOT/repo/bench/versions.env
. "$VERSIONS"
S=$ROOT/sets/$SET
DL=$ROOT/dl

# The versions this machine uses; those of other platforms may come and go.
mine() { grep -E '^[A-Z]' "$1" | grep -vE '^(ANDROID_|ODIN_LINUX|ODIN_MACOS)'; }
if [ -f "$S/versions.env" ]; then
    if diff <(mine "$S/versions.env") <(mine "$VERSIONS"); then
        exit 0
    fi
    echo "versions.env changed, but SET is still $SET: give the new versions a new SET name" >&2
    exit 1
fi

echo "== installing tool set $SET =="
mkdir -p "$S/bin" "$DL"

# fetch <url> [<sha256|sha512> <sum>]: download once into $DL, check, print the path
fetch() {
    local file=$DL/${1##*/}
    if [ ! -f "$file" ]; then
        echo "-- downloading $1" >&2
        curl -fsSL -o "$file.part" "$1"
        mv "$file.part" "$file"
    fi
    if [ -n "${3:-}" ]; then
        echo "$3 *$file" | "${2}sum" -c --quiet - >&2 || { echo "checksum mismatch: $file" >&2; return 1; }
    fi
    echo "$file"
}

# unpack <zip> <dir> [<subdir of the zip>]: complete or not there at all
unpack() {
    echo "-- unpacking ${1##*/}"
    rm -rf "$2.part"
    unzip -q "$1" -d "$2.part"
    if [ -n "${3:-}" ]; then
        mv "$2.part/$3" "$2"
        rm -rf "$2.part"
    else
        mv "$2.part" "$2"
    fi
}

# Godot editors and export templates --------------------------------------
gh=https://github.com/godotengine/godot/releases/download/$GODOT_VERSION
sums=
godot_file() {
    [ -n "$sums" ] || sums=$(curl -fsSL "$gh/SHA512-SUMS.txt")
    local sum
    sum=$(awk -v f="$1" '$2 == f || $2 == "*" f { print $1 }' <<<"$sums")
    [ -n "$sum" ] || { echo "no published checksum for $1" >&2; return 1; }
    fetch "$gh/$1" sha512 "$sum"
}
if [ ! -d "$S/godot" ]; then
    zip=$(godot_file "Godot_v${GODOT_VERSION}_win64.exe.zip")
    unpack "$zip" "$S/godot"
fi
if [ ! -d "$S/godot-mono" ]; then
    zip=$(godot_file "Godot_v${GODOT_VERSION}_mono_win64.zip")
    unpack "$zip" "$S/godot-mono" "Godot_v${GODOT_VERSION}_mono_win64"
fi
# gd looks for `godot` on PATH the Windows way, which finds only a real .exe.
cp "$S/godot/Godot_v${GODOT_VERSION}_win64.exe" "$S/bin/godot.exe"
# The .NET editor needs the folder it came in, so that one gets a wrapper.
printf '#!/bin/sh\nexec "%s" "$@"\n' "$S/godot-mono/Godot_v${GODOT_VERSION}_mono_win64.exe" >"$S/bin/godot-mono"

for kind in "" _mono; do
    dest=$(cygpath -u "$APPDATA")/Godot/export_templates/${GODOT_VERSION/-/.}${kind/_/.}
    [ -f "$dest/windows_release_x86_64.exe" ] && continue
    zip=$(godot_file "Godot_v${GODOT_VERSION}${kind}_export_templates.tpz")
    echo "-- export templates: ${dest##*/}"
    mkdir -p "$dest"
    unzip -q -j -o "$zip" 'templates/windows_*_x86_64*.exe' -d "$dest"
done

# Go ------------------------------------------------------------------------
if [ ! -d "$S/go" ]; then
    zip=go$GO_VERSION.windows-amd64.zip
    sum=$(curl -fsSL "https://dl.google.com/go/$zip.sha256")
    zip=$(fetch "https://go.dev/dl/$zip" sha256 "$sum")
    unpack "$zip" "$S/go" go
fi

# Rust ----------------------------------------------------------------------
rust=$HOME/.rustup/toolchains/$RUST_VERSION-x86_64-pc-windows-msvc
if [ ! -x "$rust/bin/cargo.exe" ]; then
    echo "-- rust $RUST_VERSION"
    "$HOME/.cargo/bin/rustup.exe" toolchain install "$RUST_VERSION-x86_64-pc-windows-msvc" --profile minimal
fi

# Swift ---------------------------------------------------------------------
# Its installer also points the user's PATH and SDKROOT at the new version;
# run_windows_remote.sh therefore sets both itself.
if [ ! -d "$(cygpath -u "$LOCALAPPDATA")/Programs/Swift/Toolchains/$SWIFT_VERSION+Asserts" ]; then
    echo "-- swift $SWIFT_VERSION"
    winget install --id Swift.Toolchain --exact --version "$SWIFT_VERSION" --silent \
        --accept-source-agreements --accept-package-agreements --disable-interactivity | tail -2
fi

# .NET ----------------------------------------------------------------------
if [ ! -d "$S/dotnet/sdk/$DOTNET_VERSION" ]; then
    echo "-- .NET SDK $DOTNET_VERSION"
    curl -fsSL -o "$DL/dotnet-install.ps1" https://dot.net/v1/dotnet-install.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$DL/dotnet-install.ps1")" \
        -Version "$DOTNET_VERSION" -InstallDir "$(cygpath -w "$S/dotnet")" -NoPath | tail -1
fi

# clone_at <url> <commit> <dir>
clone_at() {
    [ -d "$3" ] && return 0
    echo "-- ${1##*/} at $2"
    rm -rf "$3.part"
    git clone -q "$1" "$3.part"
    git -C "$3.part" checkout -q "$2"
    mv "$3.part" "$3"
}

# Odin and its bindings, which it looks for in shared/ -----------------------
if [ ! -d "$S/odin" ]; then
    zip=$(fetch "https://github.com/odin-lang/Odin/releases/download/$ODIN_VERSION/$ODIN_ZIP")
    unpack "$zip" "$S/odin" dist
fi
clone_at https://github.com/Ferinzz/Toxin "$TOXIN_COMMIT" "$S/toxin"
clone_at https://github.com/Ferinzz/Godot_Odin_Binds "$GD_CLASSES_COMMIT" "$S/odin/shared/Godot_Odin_Binds"
cp -r "$S/toxin/Toxin" "$S/toxin/GDWrapper" "$S/odin/shared/"

# godot-cpp -----------------------------------------------------------------
clone_at https://github.com/godotengine/godot-cpp "$GODOT_CPP_COMMIT" "$S/godot-cpp"

# Written last: its presence means the whole set is there.
cp "$VERSIONS" "$S/versions.env"
echo "== tool set $SET is ready =="
