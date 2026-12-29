#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

proj=$WORK/spritebench_go
rc=0
export GOWORK=off
export CGO_ENABLED=1
export GODOT_BIN=godot
[ -n "${GODOT_NEXT_PATH_DIR:-}" ] && export PATH=$GODOT_NEXT_PATH_DIR:$PATH
export GOBIN=$CACHE/gobin
# gd adds itself to go.mod as a tool of the project, with a plain `go get`,
# and that moves graphics.gd past the version go.mod names. The gd installed
# below is the one of that version already.
export GD_NO_TOOL=1

# Benchmark an alternative Go toolchain (e.g. the compiler.gd fork) by
# mounting its GOROOT and setting GO_FORK_DIR (see run.sh --go). The fork
# reports GOVERSION "gd1.26.x", which (a) fails go.mod's `go >= 1.26.1`
# directive check — it parses as language version 1.26 — so the directives in
# the work copies are relaxed, and (b) fails gd's "go1.26" prefix check for
# the fastcb overlay, so gd builds the fork's own (stock-layout-incompatible)
# runtime unpatched, which is what we want.
if [ -n "${GO_FORK_DIR:-}" ] && [ -d "$GO_FORK_DIR" ]; then
    echo "-- using Go toolchain fork: $("$GO_FORK_DIR/bin/go" version)"
    export PATH=$GO_FORK_DIR/bin:$PATH
    export GOTOOLCHAIN=local
    sed -i 's/^go 1\.26\.[0-9][0-9]*$/go 1.26/' "$proj/go.mod"
    if [ -n "${GRAPHICS_GD_DIR:-}" ] && [ -d "$GRAPHICS_GD_DIR" ]; then
        rsync -a --delete --exclude .git "$GRAPHICS_GD_DIR/" "$WORK/graphics.gd-fork/"
        sed -i 's/^go 1\.26\.[0-9][0-9]*$/go 1.26/' "$WORK/graphics.gd-fork/go.mod"
        GRAPHICS_GD_DIR=$WORK/graphics.gd-fork
    fi
fi

# The fastcb runtime overlay cannot apply to a toolchain the go command
# auto-downloads into the module cache (go refuses -overlay replacements
# there) — which is what happens when the PATH go is older than go.mod's
# directive. If a real sdk toolchain (golang.org/dl shim layout) matching
# gd's go1.27 requirement is installed, select it directly.
if [ -z "${GO_FORK_DIR:-}" ] && [ -z "${GOTOOLCHAIN:-}" ]; then
    # `|| true`: an empty glob makes ls exit non-zero, which under
    # `set -o pipefail` would abort the script (the 2>/dev/null hides why).
    sdkgo=$(ls -d "$HOME"/sdk/go1.27*/bin 2>/dev/null | sort -V | tail -1 || true)
    if [ -n "$sdkgo" ] && [ -x "$sdkgo/go" ]; then
        echo "-- using $("$sdkgo/go" version) from $sdkgo"
        export PATH=$sdkgo:$PATH
        export GOTOOLCHAIN=local
    fi
fi

# All builds go through the `gd` tool (NOT plain `go build`) so gd's build
# machinery applies (notably the fastcb resident-callback runtime overlay,
# which is what real users of `gd build` get). Benchmark a local graphics.gd
# checkout by mounting it and setting GRAPHICS_GD_DIR (see run.sh
# --graphics-gd); the gd tool is then built from the checkout's OWN module (it
# carries the complete go.sum for the tool's deps; a filesystem replace in
# spritebench_go only covers the runtime deps it imports).
if [ -n "${GRAPHICS_GD_DIR:-}" ] && [ -d "$GRAPHICS_GD_DIR" ]; then
    echo "-- using local graphics.gd from $GRAPHICS_GD_DIR"
    (cd "$proj" && go mod edit -replace "graphics.gd=$GRAPHICS_GD_DIR" && go mod tidy) \
        >"$LOGS_DIR/build.go-tidy.log" 2>&1
    (cd "$GRAPHICS_GD_DIR" && GOBIN=$GOBIN go install ./cmd/gd) \
        >>"$LOGS_DIR/build.go-tidy.log" 2>&1
else
    # The repo's go.sum is maintained against a go.work workspace, so resolve
    # modules fresh in the work copy; gd comes from the go.mod-pinned version.
    echo "-- resolving go modules + gd tool"
    # `go get` with no version means @upgrade: it would move graphics.gd
    # off the go.mod pin to whatever release is newest (today's needs a
    # newer Go than the toolchain selected above). Pin the tool build to
    # the version go.mod already requires.
    (cd "$proj" && go mod tidy \
        && gdver=$(go list -m -f '{{.Version}}' graphics.gd) \
        && go get "graphics.gd/cmd/gd@$gdver" && go install graphics.gd/cmd/gd) \
        >"$LOGS_DIR/build.go-tidy.log" 2>&1 || { echo "   FAILED: go modules (see $LOGS_DIR/build.go-tidy.log)"; exit 1; }
fi

if mode_enabled headless; then
    case $BENCH_PLATFORM in
        macos)   rel=releases/darwin/universal/spritebench_graphicsgd.app ;;
        windows) rel=releases/windows/amd64/spritebench_graphicsgd.exe ;;
        *)       rel=releases/linux/amd64/spritebench_graphicsgd ;;
    esac
    echo "-- building graphics.gd release (gd build, $BENCH_PLATFORM)"
    rm -rf "$proj/$rel"
    if (cd "$proj" && timeout 1800 "$GOBIN/gd" build) >"$LOGS_DIR/build.go.log" 2>&1 \
            && [ -e "$proj/$rel" ]; then
        # gd falls back to a stock runtime with only a buried warning when the
        # installed Go doesn't match go.mod (auto-downloaded toolchains can't
        # take overlays); surface it so the number isn't silently un-fastcb'd.
        # Not meaningful on the fork: gd correctly skips the stock overlay
        # there, and the fork's runtime carries fastcb natively.
        [ -z "${GO_FORK_DIR:-}" ] && grep -q "without the resident-callback" "$LOGS_DIR/build.go.log" && \
            echo "   WARNING: fastcb runtime patch NOT applied (install a Go toolchain matching go.mod)"
        if [ "$BENCH_PLATFORM" = macos ]; then
            NATIVE_BIN=$(find "$proj/$rel/Contents/MacOS" -type f | head -1)
        else
            NATIVE_BIN=$proj/$rel
        fi
        chmod +x "$NATIVE_BIN" 2>/dev/null || true
        # A mingw-built DLL imports the mingw runtime; copy it beside the
        # exe or the engine fails with Error 126 (module not found).
        if [ "$BENCH_PLATFORM" = windows ]; then
            for dll in libgcc_s_seh-1.dll libwinpthread-1.dll libstdc++-6.dll; do
                for d in "$HOME/spritebench-bench/mingw64/bin" "$HOME/mingw64/bin"; do
                    [ -f "$d/$dll" ] && cp -n "$d/$dll" "$(dirname "$NATIVE_BIN")/" && break
                done
            done
        fi
        run_native "$NATIVE_BIN" graphicsgd go || rc=1
    else
        echo "   FAILED: gd build (see $LOGS_DIR/build.go.log)"
        rc=1
    fi
fi

if mode_enabled android; then
    # The way a user gets their APK: `gd build`, which compiles the library
    # with its zig (fastcb patch included) and has Godot export it in release
    # mode. It goes on to pack an .aab for the store and asks for a key to sign
    # that with; there is no answer here and only the APK counts, so what
    # matters is whether a new one is there afterwards, not how gd ends.
    # (Not `gd` without arguments, as before: that is the editor's build, with
    # the code only the editor needs compiled in.)
    echo "-- building graphics.gd release (gd build, android arm64)"
    gdp=${GDPATH:-$CACHE/gd-android}
    mkdir -p "$gdp/bin" "$gdp/lib"
    if [ -z "${GDPATH:-}" ]; then
        # In the container: its own Godot (the host's may be linked against
        # another libc) and the host's zig if there is one.
        ln -sf "$(command -v godot)" "$gdp/bin/godot"
        if [ -n "${GD_MUSL_GDPATH:-}" ] && [ -d "$GD_MUSL_GDPATH" ]; then
            for f in "$GD_MUSL_GDPATH"/bin/zig* "$GD_MUSL_GDPATH"/bin/lib; do [ -e "$f" ] && ln -sfn "$f" "$gdp/bin/$(basename "$f")"; done
        fi
    fi
    cp "$BENCH_ASSETS/go-library.gdextension" "$proj/graphics/library.gdextension"
    godot_import "$proj/graphics"
    rel=$proj/releases/android/arm64/spritebench_graphicsgd.apk
    rm -f "$rel" "$proj/graphics/libandroid_arm64.so"
    (cd "$proj" && GOOS=android GOARCH=arm64 GDPATH=$gdp timeout 1800 "$GOBIN/gd" build) \
        >"$LOGS_DIR/build.go-android.log" 2>&1 </dev/null || true
    grep -q "without the resident-callback" "$LOGS_DIR/build.go-android.log" && \
        echo "   WARNING: fastcb runtime patch NOT applied (install a Go toolchain matching go.mod)"
    if [ -f "$rel" ]; then
        stage_apk graphicsgd "$rel"
    else
        echo "   FAILED: android build (see $LOGS_DIR/build.go-android.log)"
        rc=1
    fi
fi

if mode_enabled ios; then
    # Unsigned, and without a Mac: gd compiles with zig and links with lld;
    # Godot only lays out the project. It will not do that without a team id,
    # which means nothing here: sign-ios.sh signs for the real one.
    echo "-- building graphics.gd release (gd build, ios arm64)"
    sed -i 's/app_store_team_id="[^"]*"/app_store_team_id="0000000000"/' "$proj/graphics/export_presets.cfg"
    rel=$proj/releases/ios/arm64/spritebenchgo.ipa
    rm -rf "$proj/releases/ios" "$proj/graphics/go.xcframework"
    (cd "$proj" && GOOS=ios GOARCH=arm64 timeout 1800 "$GOBIN/gd" build) \
        >"$LOGS_DIR/build.go-ios.log" 2>&1 </dev/null || true
    grep -q "without the resident-callback" "$LOGS_DIR/build.go-ios.log" && \
        echo "   WARNING: fastcb runtime patch NOT applied (install a Go toolchain matching go.mod)"
    if [ -f "$rel" ]; then
        mkdir -p "$RESULTS_DIR/ipas"
        cp "$rel" "$RESULTS_DIR/ipas/graphicsgd.ipa"
        echo "   built graphicsgd.ipa (unsigned)"
    else
        echo "   FAILED: ios build (see $LOGS_DIR/build.go-ios.log)"
        rc=1
    fi
fi

if mode_enabled web; then
    # gd manages the wasm glue and web template itself.
    echo "-- building graphics.gd web export (gd build)"
    webdir=$proj/releases/js/wasm
    mkdir -p "$webdir"
    if (cd "$proj" && CGO_ENABLED=0 GOOS=js GOARCH=wasm timeout 1800 "$GOBIN/gd" build) \
            >"$LOGS_DIR/build.go-web.log" 2>&1 \
            && [ -f "$webdir/index.html" ]; then
        run_web "$webdir" index.html graphicsgd go || rc=1
    else
        echo "   FAILED: web build (see $LOGS_DIR/build.go-web.log)"
        rc=1
    fi
fi

exit $rc
