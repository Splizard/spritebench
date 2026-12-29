#!/usr/bin/env bash
# Repairs the pinned Odin bindings in place: patch_odin_bindings.sh <odin-root>
# Harmless to run again.
set -euo pipefail

# The pinned Toxin bindings declare three InputEvent engine callbacks as
# proc "fastcall", an x86-only calling convention that fails to compile for
# arm64 targets (macOS/Android/iOS). The convention is never actually relied
# on (the procs are Godot C function pointers), so patch it to "c" in the
# staged shared collection. Tmp-file dance: BSD sed (macOS) has no GNU -i.
odin_input=$1/shared/Toxin/Input/InputEvent.odin
if [ -f "$odin_input" ] && grep -q '"fastcall"' "$odin_input"; then
    sed 's/proc "fastcall"/proc "c"/' "$odin_input" >"$odin_input.tmp" \
        && mv "$odin_input.tmp" "$odin_input"
fi

# The pinned Toxin declares godot_entry_init without the GDExtensionBool
# return the engine contract requires, so the engine reads leftover register
# state: Godot 4.6 happened to see nonzero, 4.7 sees false and refuses to
# load the extension. Upstream has since fixed it; patch the pinned copy.
odin_entry=$1/shared/Toxin/main_entry.odin
if [ -f "$odin_entry" ] && ! grep -q 'Initialization) -> b8' "$odin_entry"; then
    # awk: a line break in what sed puts in is not portable (macOS).
    awk '{ sub(/initialization: \^GDE\.Initialization\) \{/, "initialization: ^GDE.Initialization) -> b8 {"); print }
         /^    initialization\.minimum_initialization_level = \.INITIALIZATION_SCENE$/ { print "    return true" }' \
        "$odin_entry" >"$odin_entry.tmp" && mv "$odin_entry.tmp" "$odin_entry"
fi
