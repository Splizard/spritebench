#!/bin/bash
# One run of one app on the iPhone. Runs on the Mac the phone is plugged into,
# called by run-ios.sh; needs libimobiledevice and pymobiledevice3, no Xcode.
#
#   ios_device.sh state <udid>
#   ios_device.sh run <udid> <signed.ipa> <timeout-seconds>
#
# The app writes its result to its own Documents folder (iOS hides what an app
# prints), and this copies it out. Nothing is attached to the app while it
# runs, so nothing slows it down. The result is the last line printed.
set -uo pipefail
export PATH=/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin

UDID=${2:?udid}
case ${1:-} in
state)
    # battery temperature in degrees C, charge in %, on power
    idevicediagnostics -u "$UDID" ioregentry AppleSmartBattery 2>/dev/null | python3 -I -c '
import plistlib, sys
d = plistlib.loads(sys.stdin.buffer.read())
def find(d, k):
    if isinstance(d, dict):
        if k in d: return d[k]
        for v in d.values():
            r = find(v, k)
            if r is not None: return r
print("%.1f,%s,%s" % (find(d, "Temperature") / 100, find(d, "CurrentCapacity"),
                      "yes" if find(d, "ExternalConnected") else "no"))' ;;
run)
    ipa=${3:?ipa} limit=${4:-600}
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    unzip -q "$ipa" 'Payload/*.app/Info.plist' -d "$tmp" || exit 1
    bundle=$(plutil -extract CFBundleIdentifier raw -o - "$tmp"/Payload/*.app/Info.plist)
    case $bundle in
        com.spritebench.*|gd.graphics.spritebench*) ;;
        *) echo "not one of the benchmark's apps: $bundle" >&2; exit 1 ;;
    esac
    ideviceinstaller -u "$UDID" uninstall "$bundle" >/dev/null 2>&1
    ideviceinstaller -u "$UDID" install "$ipa" >"$tmp/install.txt" 2>&1 \
        || { echo "install failed:"; tail -5 "$tmp/install.txt"; exit 1; } >&2
    pymobiledevice3 developer dvt launch --udid "$UDID" "$bundle --disable-render-loop" >"$tmp/launch.txt" 2>&1 </dev/null \
        || { echo "launch failed:"; tail -8 "$tmp/launch.txt"; exit 1; } >&2
    # Looking for the result is work for the phone too: leave it alone for as
    # long as no run can be over.
    waited=50; sleep 50
    until afcclient -u "$UDID" --container "$bundle" get Documents/spritebench_results.csv "$tmp/r.csv" >/dev/null 2>&1 && [ -s "$tmp/r.csv" ]; do
        [ "$waited" -lt "$limit" ] || { echo "no result after ${limit}s" >&2; break; }
        sleep 10; waited=$((waited + 10))
    done
    ideviceinstaller -u "$UDID" uninstall "$bundle" >/dev/null 2>&1
    [ -s "$tmp/r.csv" ] && tail -1 "$tmp/r.csv" ;;
*)  sed -n '2,/^set /s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
