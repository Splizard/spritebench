#!/usr/bin/env bash
# Run the benchmark on an Android device, single command:
#
#   ./bench/run-android.sh
#
# Builds debug-signed arm64 APKs inside the benchmark container (gdscript,
# cpp, rust ×2, go, cs, odin), then installs and runs each one on the
# adb-connected device, scraping frame times from logcat (the implementations
# print them between SPRITEBENCH_RESULTS markers on mobile). Languages with no
# Android support (swift, musl) score an explicit 0 fps. The APKs bake in
# --disable-render-loop so the numbers measure per-frame binding overhead,
# not the phone's GPU.
#
# --local builds the APKs with build-android.sh instead of the container, and
# --built measures the ones that are in the results folder already. A phone on
# another computer: forward that computer's adb server and name the port,
#   ssh -fN -L 127.0.0.1:5047:127.0.0.1:5037 <host>
#   ANDROID_ADB_SERVER_PORT=5047 ./bench/run-android.sh ...
# (both adb must be of the same version, or one restarts the other's server).
set -euo pipefail
cd "$(dirname "$0")"

SERIAL=${ANDROID_SERIAL:-}
LANGS="gdscript cpp rust go cs odin"
RUN_NAME=""
NO_BUILD=""
TIMEOUT=${BENCH_RUN_TIMEOUT:-900}
COOLDOWN=30
COOL_TO=""
BUILD=container
REPEATS=1
GRAPHICS_GD=""

usage() {
    cat <<'EOF'
usage: run-android.sh [options]

  --serial <adb-serial>       device to run on (default: the only one attached)
  --langs "gdscript cpp"      subset of android-capable languages
                              (gdscript cpp rust go cs odin)
  --name <run-name>           results dir name (default <timestamp>-android);
                              reuse a name to merge results across platforms
  --timeout <seconds>         per-run timeout on the device (default 900)
  --cooldown <seconds>        pause between runs to limit thermal throttling
                              carry-over (default 30)
  --cool-to <degrees C>       after the pause also wait until the battery is no
                              warmer than this, for ten minutes at most
  --repeats <n>               run the whole set n times, interleaved, so the
                              plot can show the spread (default 1)
  --graphics-gd <path>        benchmark a local graphics.gd checkout (go leg)
  --no-build                  reuse the existing container image
  --local                     build the APKs without the container
  --built                     build nothing, measure results/<run-name>/apks
EOF
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --serial)   SERIAL=$2; shift 2 ;;
        --langs)    LANGS=$2; shift 2 ;;
        --name)     RUN_NAME=$2; shift 2 ;;
        --timeout)  TIMEOUT=$2; shift 2 ;;
        --cooldown) COOLDOWN=$2; shift 2 ;;
        --cool-to)  COOL_TO=$2; shift 2 ;;
        --repeats)  REPEATS=$2; shift 2 ;;
        --graphics-gd) GRAPHICS_GD=$2; shift 2 ;;
        --no-build) NO_BUILD="--no-build"; shift ;;
        --local)    BUILD=local; shift ;;
        --built)    BUILD=none; shift ;;
        -h|--help)  usage ;;
        *) echo "unknown option: $1"; usage ;;
    esac
done

RUN_NAME=${RUN_NAME:-$(date +%Y%m%d-%H%M%S)-android}
adb=(adb)
[ -n "$SERIAL" ] && adb=(adb -s "$SERIAL")

state=$("${adb[@]}" get-state 2>&1) || {
    echo "no usable adb device (${state}); plug one in or pass --serial" >&2
    exit 1
}

pkg_for() {
    case "$1" in
        gds)                       echo com.spritebench.gdscript ;;
        cpp)                       echo com.spritebench.cpp ;;
        rustbalanced)              echo com.spritebench.rust ;;
        rustdisengaged)            echo com.spritebench.rustdisengaged ;;
        cs)                        echo com.spritebench.cs ;;
        odin)                      echo com.spritebench.odin ;;
        graphicsgd)                echo com.example.spritebench_graphicsgd ;;
        *)                         echo "unknown apk label: $1" >&2; return 1 ;;
    esac
}

case $BUILD in
    container)
        echo "== building APKs in the container =="
        build_args=(--langs "$LANGS" --modes android --name "$RUN_NAME")
        [ -n "$GRAPHICS_GD" ] && build_args+=(--graphics-gd "$GRAPHICS_GD")
        ./run.sh "${build_args[@]}" $NO_BUILD || true ;;
    local)
        echo "== building APKs here =="
        ./build-android.sh --langs "$LANGS" --name "$RUN_NAME" || true ;;
esac

RESULTS=results/$RUN_NAME
mkdir -p "$RESULTS/logs"
if ! compgen -G "$RESULTS/apks/*.apk" >/dev/null; then
    echo "no APKs were produced; see the container output above" >&2
    exit 1
fi

echo "== device: $("${adb[@]}" shell getprop ro.product.model | tr -d '\r') =="
"${adb[@]}" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
# Keep the screen on, and put the owner's setting back however this ends.
stay_on=$("${adb[@]}" shell settings get global stay_on_while_plugged_in | tr -d '\r')
installed=()
stream=""
restore_phone() {
    [ -z "$stream" ] || kill "$stream" 2>/dev/null || true
    local p
    for p in ${installed[@]+"${installed[@]}"}; do
        "${adb[@]}" shell am force-stop "$p" >/dev/null 2>&1 || true
        "${adb[@]}" uninstall "$p" >/dev/null 2>&1 || true
    done
    "${adb[@]}" shell settings put global stay_on_while_plugged_in "${stay_on:-0}" >/dev/null 2>&1 || true
}
trap restore_phone EXIT
trap 'exit 130' INT TERM
"${adb[@]}" shell svc power stayon true >/dev/null 2>&1 || true
if "${adb[@]}" shell dumpsys window | grep -q 'isKeyguardShowing=true'; then
    echo "the phone is locked; unlock it and start again" >&2
    exit 1
fi

# An app stays installed for all passes: Android checks every install, and after
# a few of the same app that took minutes.
install_app() {
    local p=$1 apk=$2 try
    case " ${installed[*]-} " in *" $p "*) return 0 ;; esac
    for try in 1 2; do
        if timeout 300 "${adb[@]}" install -r -g "$apk" >/dev/null; then
            installed+=("$p"); return 0
        fi
        echo "   install failed or hung (try $try)"
    done
    return 1
}

# What the phone was like right before a run: battery temperature in degrees
# C and percent, Android's thermal status (0: not throttling), screen, power,
# and how busy the processor was with nothing of ours running.
CONDITIONS=$RESULTS/logs/conditions.csv
[ -f "$CONDITIONS" ] || echo "time,pass,label,battery_c,battery_pct,thermal_status,screen,powered,busy_pct,cooled_s,sprites" >"$CONDITIONS"
battery_temp() { "${adb[@]}" shell dumpsys battery | tr -d '\r' | awk '/^  temperature:/{printf "%.1f", $2/10}'; }
phone_state() {
    "${adb[@]}" shell 'dumpsys battery; dumpsys thermalservice; dumpsys power' | tr -d '\r' | awk '
        /^  temperature:/ {t=$2/10} /^  level:/ {l=$2}
        /powered: true/ {p="yes"} /^Thermal Status:/ {h=$3}
        /mWakefulness=/ {split($0,a,"="); w=a[2]}
        END {printf "%.1f,%s,%s,%s,%s", t, l, h, w, p==""?"no":p}'
}
# Percent of all cores in use over three seconds; one core kept busy is 12.5.
phone_busy() {
    "${adb[@]}" shell 'head -1 /proc/stat; sleep 3; head -1 /proc/stat' | tr -d '\r' | awk '
        {s=0; for (i=2; i<=9; i++) s+=$i; idle=$5+$6}
        NR==1 {s0=s; i0=idle}
        END {if (NR<2 || s==s0) print "unknown"; else printf "%.0f", 100*(1-(idle-i0)/(s-s0))}'
}
# Wait for the phone to be quiet; prints how busy it was at last. A loop left
# behind by a test once cost C++ nine tenths of its result, and nothing but the
# battery temperature gave it away.
MAX_BUSY=8
settle() {
    local busy try
    for try in $(seq 30); do
        busy=$(phone_busy)
        [ "$busy" != unknown ] && [ "$busy" -le "$MAX_BUSY" ] && { echo "$busy"; return 0; }
        sleep 7
    done
    echo "$busy"; return 1
}
# Pause between runs; prints the seconds it took.
cool() {
    local waited=$COOLDOWN
    sleep "$COOLDOWN"
    if [ -n "$COOL_TO" ]; then
        while awk -v t="$(battery_temp)" -v m="$COOL_TO" 'BEGIN{exit !(t>m)}' && [ "$waited" -lt $((COOLDOWN + 600)) ]; do
            sleep 15; waited=$((waited + 15))
        done
    fi
    echo "$waited"
}

# --langs limits the device runs as well as the builds: stale APKs from
# earlier runs into the same results dir must not re-run (and overwrite
# CSVs) when only a subset was requested.
lang_of() {
    case "$1" in
        gds) echo gdscript ;;
        cpp) echo cpp ;;
        rustbalanced|rustdisengaged) echo rust ;;
        cs) echo cs ;;
        odin) echo odin ;;
        graphicsgd) echo go ;;
    esac
}

rc=0
first=1
# The repeat wraps the APK loop rather than sitting inside it, so the passes
# interleave. Measured one language at a time, a phone that heats up over the
# run would load all of that drift onto whichever ran last; rotating spreads
# it across every language instead. The cooldown between runs still applies.
apks=("$RESULTS"/apks/*.apk)
napks=${#apks[@]}
for pass in $(seq 1 "$REPEATS"); do
if [ "$REPEATS" -gt 1 ]; then echo "######## pass $pass/$REPEATS ########"; fi
# Rotate which language goes first each pass. The phone warms up over a pass
# and the run order is otherwise alphabetical, so a fixed order hands whichever
# runs first a cool device every time -- worth 22-35% here, enough to put cpp
# above odin on this device when every desktop platform has it the other way.
# Rotating spreads the cool slot around instead of compounding the same bias.
for i in $(seq 0 $((napks - 1))); do
    apk=${apks[$(( (i + pass - 1) % napks ))]}
    label=$(basename "$apk" .apk)
    case " $LANGS " in
        *" $(lang_of "$label") "*) ;;
        *) continue ;;
    esac
    pkg=$(pkg_for "$label") || { rc=1; continue; }
    csv=$RESULTS/${label}_android_sprites.csv
    log=$RESULTS/logs/run.$label.android.log
    # One row per pass; the first truncates so a re-run replaces its old
    # result, later ones append.
    if [ "$pass" -gt 1 ]; then
        log=$RESULTS/logs/run.$label.android.pass$pass.log
    else
        rm -f "$csv"
    fi

    install_app "$pkg" "$apk" || { echo "   FAILED: install $label"; rc=1; continue; }
    cooled=0
    [ "$first" = 1 ] || cooled=$(cool)
    first=0

    if ! busy=$(settle); then
        echo "   the phone stays busy ($busy% of all cores) with something else; stopping here" >&2
        exit 1
    fi
    state=$(phone_state),$busy
    echo "-- running $label on device (cooled ${cooled}s; battery C,%,thermal,screen,power,busy%: $state)"
    began=$(date '+%F %T')
    "${adb[@]}" logcat -c || true
    # Resolve the exported launcher activity (GodotAppLauncher on Godot 4.6;
    # the name varies across versions) and start it directly. Godot's main
    # activity itself is not exported, and monkey is broken on emulators
    # without input devices.
    component=$("${adb[@]}" shell cmd package resolve-activity --brief \
        -c android.intent.category.LAUNCHER "$pkg" 2>/dev/null | tr -d '\r' | tail -1)
    if [ -z "$component" ] || [ "${component#*/}" = "$component" ]; then
        echo "   FAILED: no launchable activity found for $pkg"; rc=1; continue
    fi
    launch() {
        "${adb[@]}" shell am start -a android.intent.action.MAIN \
            -c android.intent.category.LAUNCHER -n "$component" >/dev/null 2>&1 || true
    }
    # One open stream instead of asking again and again: reading the log every
    # few seconds is work for the phone too, and a burst of it can make frames
    # late just when the phone has lowered its clock.
    "${adb[@]}" logcat -s 'godot:*' >"$log" 2>/dev/null &
    stream=$!
    launch

    waited=0
    relaunched=""
    while ! grep -q SPRITEBENCH_RESULTS_END "$log"; do
        if [ $((waited % 20)) = 0 ] && [ "$waited" -gt 0 ] \
                && ! "${adb[@]}" shell pidof "$pkg" >/dev/null 2>&1; then
            grep -q SPRITEBENCH_RESULTS_END "$log" && break
            # Seen once: Android closed the app's window before the engine had
            # started, and the same APK ran fine the next time. Nothing was
            # measured then, so it gets one more start; an app that dies later
            # does not.
            if [ -z "$relaunched" ] && ! grep -q "OpenGL API" "$log"; then
                echo "   app closed before the engine started; starting it once more"
                relaunched=1
                launch
            else
                echo "   app exited without producing results (see $log)"
                break
            fi
        fi
        if [ "$waited" -ge "$TIMEOUT" ]; then
            echo "   timeout after ${TIMEOUT}s"
            break
        fi
        sleep 2
        waited=$((waited + 2))
    done
    kill "$stream" 2>/dev/null || true
    wait "$stream" 2>/dev/null || true
    stream=""

    "${adb[@]}" shell am force-stop "$pkg" >/dev/null 2>&1 || true

    row=$RESULTS/.row.$$.csv
    if python3 ./assets/extract_logcat_results.py "$log" "$row"; then
        cat "$row" >>"$csv"
        rm -f "$row"
        echo "$began,$pass,$label,$state,$cooled,$(tail -1 "$csv" | cut -d' ' -f1)" >>"$CONDITIONS"
        echo "   ok: $(tail -1 "$csv") -> $(basename "$csv")"
    else
        echo "$began,$pass,$label,$state,$cooled," >>"$CONDITIONS"
        echo "   FAILED: no results captured (see $log)"
        rc=1
    fi
done
done

# User rule: languages that cannot run on this platform score an explicit
# 0 (sprites) instead of being omitted. (musl is exempt: it's a Linux-only
# variant of the Go entry, so it's absent rather than scored 0.)
for label in swift; do
    csv=$RESULTS/${label}_android_sprites.csv
    [ -f "$csv" ] || { echo 0 >"$csv"; echo "-- $label: unsupported on android -> scored 0 fps"; }
done

echo "== plotting =="
cp assets/plot.py "$RESULTS/plot.py"
if python3 -c 'import seaborn, pandas, matplotlib' 2>/dev/null; then
    (cd "$RESULTS" && MPLBACKEND=Agg python3 plot.py)
else
    echo "no plotting stack available locally; run plot.py in $RESULTS later"
fi

echo "results in: bench/$RESULTS"
exit $rc
