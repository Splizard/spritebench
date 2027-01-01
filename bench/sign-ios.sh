#!/bin/bash
# Sign the iPhone apps that build-ios.sh made. This is the one step that needs
# the Apple developer key, so a person runs it, once per build:
#
#   ./bench/sign-ios.sh
#
# Run it on the computer with this repo. It goes over ssh to the Mac that built
# the apps and has the key, signs them there, and copies the signed .ipa files
# to the Mac the iPhone is plugged into. macOS asks for the keychain's password
# itself; this script never sees, stores or passes on a password.
#
# Options, needed only if it cannot decide by itself:
#   --keychain <name>   default: spritebench.keychain if there is one, else login
#   --identity <sha1>   which signing key, if there are several
#   --profile <file>    which provisioning profile
#   --udid <udid>       the iPhone, default the one plugged into the second Mac
#   --only <app>        sign only this app (odin, cpp, ...), into a folder of its
#                       own, signed-<app>; the others stay as they are
#   --rehearse          do everything with a throwaway signature instead: no
#                       keychain, no profile, and the result does not install
set -euo pipefail

BUILD_HOST=${SPRITEBENCH_XCODE_HOST:-mac-mini}
PHONE_HOST=${SPRITEBENCH_IPHONE_HOST:-mac-studio}
DIR=spritebench-phones/out

die() { echo "sign-ios: $1" >&2; exit 1; }

# ---- on the Mac with the key ---------------------------------------------

# field <plist> <key path>: a value, or nothing
field() { /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null || true; }

# fits <decoded profile> <bundle ids>: prints why not, or nothing if it fits
fits() {
    local prof=$1 app team id ids=$2
    [ "$(date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$(plutil -extract ExpirationDate raw -o - "$prof")" +%s)" -gt "$(date +%s)" ] \
        || { echo "expired"; return; }
    [ "$(field "$prof" Entitlements:get-task-allow)" = true ] || { echo "not for development"; return; }
    field "$prof" ProvisionedDevices | grep -q "$UDID" || { echo "does not list this iPhone"; return; }
    team=$(field "$prof" TeamIdentifier:0)
    app=$(field "$prof" Entitlements:application-identifier)
    for id in $ids; do
        # unquoted: the profile's own * is meant as a pattern
        [[ "$team.$id" == $app ]] || { echo "covers $app only"; return; }
    done
    if [ "$IDENTITY" != - ]; then
        local n=0
        while plutil -extract "DeveloperCertificates.$n" raw -o - "$prof" >"$TMP/cert.b64" 2>/dev/null; do
            [ "$(base64 -D <"$TMP/cert.b64" | shasum | cut -c1-40 | tr a-f A-F)" = "$IDENTITY" ] && return
            n=$((n + 1))
        done
        echo "is for another key"
    fi
}

sign_all() {
    cd "$HOME/$DIR"
    TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
    local ipa n app bundle ids="" out=signed prof="" team f why found
    [ -z "$ONLY" ] || out=signed-$ONLY
    ls unsigned/${ONLY:-*}.ipa >/dev/null 2>&1 || die "no apps in ~/$DIR/unsigned; run build-ios.sh first"
    for ipa in unsigned/${ONLY:-*}.ipa; do
        n=$(basename "$ipa" .ipa)
        mkdir -p "$TMP/$n"
        unzip -q "$ipa" -d "$TMP/$n"
        app=$(echo "$TMP/$n"/Payload/*.app)
        ids="$ids $(field "$app/Info.plist" CFBundleIdentifier)"
    done

    if [ -n "$REHEARSE" ]; then
        IDENTITY=-; out=rehearsed${ONLY:+-$ONLY}
        echo "rehearsal: a throwaway signature, no keychain and no profile"
    else
        if [ -z "$KEYCHAIN" ]; then
            KEYCHAIN=login.keychain
            security list-keychains | grep -q '/spritebench\.keychain' && KEYCHAIN=spritebench.keychain
            [ -e "$HOME/Library/Keychains/spritebench.keychain-db" ] && KEYCHAIN=spritebench.keychain
        fi
        echo "Unlocking $KEYCHAIN; the password goes to macOS only."
        security unlock-keychain "$KEYCHAIN"
        if [ -z "$IDENTITY" ]; then
            security find-identity -v -p codesigning "$KEYCHAIN" | grep 'Apple Development' >"$TMP/ids" || true
            case $(wc -l <"$TMP/ids" | tr -d ' ') in
                1) IDENTITY=$(awk '{print $2}' "$TMP/ids") ;;
                0) die "no \"Apple Development\" key in $KEYCHAIN; name another with --keychain" ;;
                *) cat "$TMP/ids" >&2; die "several keys; choose one with --identity <the long number>" ;;
            esac
        fi
        found=""
        for f in ${PROFILE:+"$PROFILE"} \
                "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"/*.mobileprovision \
                "$HOME/Library/MobileDevice/Provisioning Profiles"/*.mobileprovision; do
            [ -f "$f" ] || continue
            security cms -D -i "$f" -o "$TMP/prof.plist" 2>/dev/null || continue
            why=$(fits "$TMP/prof.plist" "$ids")
            if [ -z "$why" ]; then found=$f; break; fi
            echo "   profile \"$(field "$TMP/prof.plist" Name)\": $why"
            [ -z "$PROFILE" ] || die "that profile will not do"
        done
        [ -n "$found" ] || die "no profile for this iPhone and:$ids"
        prof=$found
        team=$(field "$TMP/prof.plist" TeamIdentifier:0)
        echo "Using profile \"$(field "$TMP/prof.plist" Name)\", valid until $(plutil -extract ExpirationDate raw -o - "$TMP/prof.plist")"
    fi

    local hint="
(\"errSecInternalComponent\" means macOS wants to ask on its own screen whether
codesign may use the key: run the same command in Terminal on that Mac, see
the last lines of this script for how it starts there)"
    [ -z "$REHEARSE" ] || hint=""
    rm -rf "$out.new"; mkdir "$out.new"
    for ipa in unsigned/${ONLY:-*}.ipa; do
        n=$(basename "$ipa" .ipa)
        app=$(echo "$TMP/$n"/Payload/*.app)
        bundle=$(field "$app/Info.plist" CFBundleIdentifier)
        local opts=(--force --timestamp=none --sign "$IDENTITY")
        [ -n "$REHEARSE" ] || opts+=(--keychain "$KEYCHAIN")
        # What is inside the app first, then the app around it.
        find "$app" -depth \( -name '*.dylib' -o -name '*.framework' \) -print | while IFS= read -r f; do
            codesign "${opts[@]}" "$f" 2>>"$TMP/log" || exit 1
        done || { cat "$TMP/log" >&2; die "could not sign the libraries of $n$hint"; }
        if [ -z "$REHEARSE" ]; then
            cp "$prof" "$app/embedded.mobileprovision"
            cat >"$TMP/ent.plist" <<ENT
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>application-identifier</key><string>$team.$bundle</string>
  <key>com.apple.developer.team-identifier</key><string>$team</string>
  <key>get-task-allow</key><true/>
</dict></plist>
ENT
            opts+=(--entitlements "$TMP/ent.plist")
        fi
        codesign "${opts[@]}" "$app" 2>>"$TMP/log" || { cat "$TMP/log" >&2; die "could not sign $n$hint"; }
        codesign --verify --deep --strict "$app" || die "the signature of $n does not hold"
        (cd "$TMP/$n" && zip -qry "$HOME/$DIR/$out.new/$n.ipa" Payload)
        echo "   signed $n ($bundle)"
    done
    rm -rf "$out"; mv "$out.new" "$out"
}

if [ "${1:-}" = --on-the-mac ]; then
    KEYCHAIN=$2 IDENTITY=$3 PROFILE=$4 UDID=$5 REHEARSE=$6 ONLY=${7:-}
    sign_all
    exit
fi

# ---- on the computer with the repo ---------------------------------------

KEYCHAIN="" IDENTITY="" PROFILE="" UDID="" REHEARSE="" ONLY=""
while [ $# -gt 0 ]; do
    case "$1" in
        --keychain) KEYCHAIN=$2; shift 2 ;;
        --identity) IDENTITY=$2; shift 2 ;;
        --profile)  PROFILE=$2; shift 2 ;;
        --udid)     UDID=$2; shift 2 ;;
        --only)     ONLY=$2; shift 2 ;;
        --rehearse) REHEARSE=1; shift ;;
        *) sed -n '2,/^set /s/^# \{0,1\}//p' "$0"; exit 1 ;;
    esac
done
[ -n "$UDID" ] || UDID=$(ssh -o BatchMode=yes "$PHONE_HOST" '/opt/homebrew/bin/idevice_id -l' | head -1)
[ -n "$UDID" ] || die "no iPhone on $PHONE_HOST"
[[ "$ONLY" =~ ^[a-z]*$ ]] || die "no such app: $ONLY"
out=signed; [ -z "$REHEARSE" ] || out=rehearsed
out=$out${ONLY:+-$ONLY}

# On the Mac itself this is: bash ~/spritebench-phones/out/sign-ios.sh
# --on-the-mac <keychain> <identity> <profile> <udid> "" "", with "" for each
# that it should find by itself.
scp -q "$0" "$BUILD_HOST:$DIR/sign-ios.sh"
printf -v args ' %q' "$KEYCHAIN" "$IDENTITY" "$PROFILE" "$UDID" "$REHEARSE" "$ONLY"
tty=-t; [ -t 0 ] || tty=-T
ssh $tty "$BUILD_HOST" "bash $DIR/sign-ios.sh --on-the-mac$args"
echo "Copying to $PHONE_HOST"
ssh -o BatchMode=yes "$PHONE_HOST" "mkdir -p $DIR/$out"
ssh -o BatchMode=yes "$BUILD_HOST" "tar -C $DIR/$out -cf - ." | ssh -o BatchMode=yes "$PHONE_HOST" "tar -C $DIR/$out -xf - && ls -l $DIR/$out"
echo "Done: the apps are in ~/$DIR/$out on $PHONE_HOST."
