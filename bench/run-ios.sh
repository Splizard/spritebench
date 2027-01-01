#!/usr/bin/env bash
# Run the benchmark on an iPhone that is plugged into a Mac:
#
#   ./bench/build-ios.sh --name <run-name>     build the apps, unsigned
#   ./bench/sign-ios.sh                        sign them (a person does this)
#   ./bench/run-ios.sh --name <run-name> --repeats 5
#
# The signed apps are on the Mac with the phone, in
# ~/spritebench-phones/out/signed; every pass installs, runs and removes the
# same files. That Mac needs no Xcode, see scripts/ios_device.sh.
#
# Languages with no iOS support score an explicit 0.
set -euo pipefail
cd "$(dirname "$0")"

HOST=${SPRITEBENCH_IPHONE_HOST:-mac-studio}
LANGS="gdscript cpp rust rustdisengaged go cs odin"
RUN_NAME=""
TIMEOUT=600
REPEATS=1
COOLDOWN=30
COOL_TO=""
FROM=signed

usage() {
    cat <<'USAGE'
usage: run-ios.sh [options]

  --host <ssh-host>       the Mac the phone is plugged into (default mac-studio)
  --langs "gdscript go"   subset of languages
                          (gdscript cpp rust rustdisengaged go cs odin)
  --name <run-name>       results dir name (default <timestamp>-ios)
  --from <folder>         where in ~/spritebench-phones/out the signed apps are
                          (default signed; sign-ios.sh --only makes others)
  --repeats <n>           run the whole set n times, in turns (default 1)
  --timeout <seconds>     give up on a run after this long (default 600)
  --cooldown <seconds>    pause between runs (default 30)
  --cool-to <degrees C>   after the pause also wait until the battery is no
                          warmer than this, for ten minutes at most
USAGE
    exit 1
}
while [ $# -gt 0 ]; do
    case "$1" in
        --host)     HOST=$2; shift 2 ;;
        --langs)    LANGS=$2; shift 2 ;;
        --name)     RUN_NAME=$2; shift 2 ;;
        --from)     FROM=$2; shift 2 ;;
        --repeats)  REPEATS=$2; shift 2 ;;
        --timeout)  TIMEOUT=$2; shift 2 ;;
        --cooldown) COOLDOWN=$2; shift 2 ;;
        --cool-to)  COOL_TO=$2; shift 2 ;;
        *) usage ;;
    esac
done
RUN_NAME=${RUN_NAME:-$(date +%Y%m%d-%H%M%S)-ios}

label_of() {
    case "$1" in
        gdscript) echo gds ;; rust) echo rustbalanced ;; go) echo graphicsgd ;;
        cpp|rustdisengaged|cs|odin) echo "$1" ;;
        *) echo "no iOS app for $1" >&2; return 1 ;;
    esac
}

SSH=(ssh -n -o BatchMode=yes "$HOST")
DIR=spritebench-phones
UDID=$("${SSH[@]}" '/opt/homebrew/bin/idevice_id -l' | head -1)
[ -n "$UDID" ] || { echo "no iPhone on $HOST" >&2; exit 1; }
"${SSH[@]}" "mkdir -p $DIR"
scp -q scripts/ios_device.sh "$HOST:$DIR/"
labels=()
for lang in $LANGS; do labels+=("$(label_of "$lang")"); done
for l in "${labels[@]}"; do
    "${SSH[@]}" "test -f $DIR/out/$FROM/$l.ipa" || { echo "$l.ipa is not in ~/$DIR/out/$FROM on $HOST; build and sign first" >&2; exit 1; }
done

RESULTS=results/$RUN_NAME
mkdir -p "$RESULTS/logs"
CONDITIONS=$RESULTS/logs/conditions.csv
[ -f "$CONDITIONS" ] || echo "time,pass,label,battery_c,battery_pct,powered,cooled_s,sprites" >"$CONDITIONS"
state() { "${SSH[@]}" "bash $DIR/ios_device.sh state $UDID" || echo ",,"; }
cool() {
    local waited=$COOLDOWN
    sleep "$COOLDOWN"
    if [ -n "$COOL_TO" ]; then
        while awk -v t="$(state | cut -d, -f1)" -v m="$COOL_TO" 'BEGIN{exit !(t>m)}' && [ "$waited" -lt $((COOLDOWN + 600)) ]; do
            sleep 15; waited=$((waited + 15))
        done
    fi
    echo "$waited"
}

rc=0
first=1
n=${#labels[@]}
for pass in $(seq 1 "$REPEATS"); do
    if [ "$REPEATS" -gt 1 ]; then echo "######## pass $pass/$REPEATS ########"; fi
    # Another language goes first in every pass, as in run-android.sh: the
    # phone warms up over a pass, and a fixed order would always give the same
    # ones the cool phone.
    for i in $(seq 0 $((n - 1))); do
        label=${labels[$(( (i + pass - 1) % n ))]}
        csv=$RESULTS/${label}_ios_sprites.csv
        log=$RESULTS/logs/run.$label.ios.pass$pass.log
        [ "$pass" -gt 1 ] || rm -f "$csv"
        cooled=0
        [ "$first" = 1 ] || cooled=$(cool)
        first=0
        s=$(state)
        echo "-- running $label (cooled ${cooled}s; battery C,%,power: $s)"
        began=$(date '+%F %T')
        row=""
        if "${SSH[@]}" "bash $DIR/ios_device.sh run $UDID $DIR/out/$FROM/$label.ipa $TIMEOUT" >"$log" 2>&1; then
            row=$(tail -1 "$log" | grep -E '^[0-9]+ [0-9]+ [0-9.]+$' || true)
        fi
        if [ -n "$row" ]; then
            echo "$row" >>"$csv"
            echo "   ok: $row"
        else
            echo "   FAILED: $(tail -1 "$log")"
            rc=1
        fi
        echo "$began,$pass,$label,$s,$cooled,${row%% *}" >>"$CONDITIONS"
    done
done

# Cannot run on this phone at all: SwiftGodot needs iOS 17, an iPhone 8 stops
# at 16.
echo 0 >"$RESULTS/swift_ios_sprites.csv"
echo "results in: bench/$RESULTS"
exit $rc
