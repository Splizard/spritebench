package main

import "shared:Toxin/Toxin"
import class "shared:Toxin/Toxin/classes"
import Classes "shared:Toxin/GD_Classes"
import GDW "shared:Toxin/GDWrapper"
import "shared:Toxin/GDWrapper/gdAPI"
import GDE "shared:Toxin/GDWrapper/gdAPI/gdextension"
import "core:fmt"
import "core:os"
import "base:runtime"
import "core:math"
import "core:slice"
import "core:strconv"
import "core:strings"

// Odin's -subtarget:android always links the NDK native_app_glue, whose
// ANativeActivity_onCreate references android_main; a GDExtension library is
// loaded by Godot's own activity and never enters through the glue, but
// dlopen still needs the symbol to resolve.
when ODIN_PLATFORM_SUBTARGET == .Android {
    @(export)
    android_main :: proc "c" (app: rawptr) {}
}

@(export)
godot_entry_init :: proc "c" (p_get_proc_address: GDE.InterfaceGetProcAddress, p_library: GDE.ClassDB, initialization: ^GDE.Initialization) -> b8 {
    context = runtime.default_context()
    append(&setup.classes.scene, &THIS_CLASS_NAME_deets)
    return Toxin.toxin_entry(p_get_proc_address, p_library, initialization, &setup)
}

setup: Toxin.inits_deinits = {
    core_init = proc "c" (userdata: rawptr) {
        context = runtime.default_context()
        Toxin.register_mainloop_callbacks({
            startup_func = MainLoopStartupCallback,
            frame_func = MainLoopFrameCallback,
        })
    },
}

texture: Classes.Texture2D
os_obj: Classes.OS
scene_tree_obj: Toxin.ObjectPtr
root: Toxin.ObjectPtr

// Sprites-at-target benchmark: find the largest sprite count this language
// sustains at the target frame rate. The target is the screen refresh rate
// where one is known (mobile), falling back to 60 fps headless (where the
// refresh rate is unknown). A window sustains the target only if its 1% low (99th-percentile
// frame time) holds 0.95×target, so frames that miss the budget fail the
// window even when the median pace is fine. Doubling/halving brackets the
// count, binary search refines it, and a best-of-3 verify re-measures at the
// answer, walking the count down until the median window passes.
// The result is one line: "<max_sprites> <target_fps> <fps_at_max>".
global_warmup::600
window_warmup::40
window_measure::120
start_count::20000
min_count::1250
max_count::2560000
sustain::0.95
refine_rounds::6
confirm_fails::2
low_index::window_measure * 99 / 100
verify_windows::3
verify_step::16

target: f64 = 60
times: [window_measure]f64
sprites: [dynamic]Toxin.ObjectPtr
lo: int = 0
hi: int = 0
rounds: int = 0
fails: int = 0
verifying: bool = false
verify_fps: [verify_windows]f64
verify_done: int = 0
trace: bool = false
done: bool = false
global_frame: int = 0
window_frame: int = 0

set_count :: proc(n: int) {
    for len(sprites) > n {
        s := pop(&sprites)
        class.Node_queue_free(s)
    }
    for len(sprites) < n {
        inst := Toxin.instantiate(&THIS_CLASS_NAME_deets)
        readable: Toxin.Bool = false
        internal: Classes.Node_InternalMode = .INTERNAL_MODE_DISABLED
        class.Node_add_child(root, &inst, &readable, &internal)
        append(&sprites, inst)
    }
    window_frame = 0
}

new_gdstring :: proc(text: cstring) -> GDW.gdstring {
    s: GDW.gdstring
    gdAPI.Strings_Utils.NewWithUtf8Chars(&s, text)
    return s
}

has_feature :: proc(tag: cstring) -> bool {
    tagS := new_gdstring(tag)
    defer GDW.gdstring_M_List.Destroy(&tagS)
    return bool(class.OS_has_feature(os_obj, &tagS))
}

// Print through Godot rather than stdout so the line reaches logcat / the JS
// console on android/web (stdout is dropped there).
godot_print :: proc(text: cstring) {
    @(static) print_fn: GDE.PtrUtilityFunction
    if print_fn == nil {
        sn: GDW.StringName
        gdAPI.StringName_Utils.Utf8Chars(&sn, "print")
        print_fn = gdAPI.Variant_Utils.GetPtrUtilityFunction(&sn, 2648703342)
    }
    s := new_gdstring(text)
    defer GDW.gdstring_M_List.Destroy(&s)
    v: GDW.Variant
    GDW.StringToVariant(&v, s)
    args := [1]rawptr{&v}
    print_fn(nil, cast(GDE.ConstTypePtrargs)raw_data(args[:]), 1)
}

quit_tree :: proc() {
    code: GDW.Int = 0
    class.SceneTree_quit(scene_tree_obj, &code)
}

report :: proc(count: int, fps: f64) {
    done = true
    line := fmt.aprintf("%d %d %.2f", count, int(math.round(target)), fps)

    if has_feature("ios") {
        // iOS os_log redacts dynamic strings as <private>, so console
        // scraping is useless. Write to the app sandbox and pull it off
        // the device via AFC (see run-ios.sh).
        dir := class.OS_get_user_data_dir(os_obj)
        buf: [512]u8
        n := gdAPI.Strings_Utils.ToUtf8Chars(&dir, raw_data(buf[:]), len(buf))
        path := fmt.aprintf("%s/spritebench_results.csv", string(buf[:n]))
        _ = os.write_entire_file(path, transmute([]u8)fmt.aprintf("%s\n", line))
        quit_tree()
        return
    }

    if has_feature("android") || has_feature("web") {
        // Captured from logcat / the browser console by the automated
        // benchmark.
        godot_print("SPRITEBENCH_RESULTS_BEGIN")
        godot_print(strings.clone_to_cstring(line))
        godot_print("SPRITEBENCH_RESULTS_END")
        quit_tree()
        return
    }

    output_path := os.get_env_alloc("SPRITEBENCH_OUTPUT", context.allocator)
    if output_path != "" {
        _ = os.write_entire_file(output_path, transmute([]u8)fmt.aprintf("%s\n", line))
    } else {
        fmt.println(line)
    }
}

MainLoopFrameCallback :: proc "c" () {
    context = runtime.default_context()
    if done {
        return
    }
    delta := class.Node_get_process_delta_time(root)
    global_frame+=1
    if global_frame <= global_warmup {
        return
    }
    window_frame+=1
    if window_frame <= window_warmup {
        return
    }
    i := window_frame - window_warmup - 1
    times[i] = f64(delta)
    if i < window_measure - 1 {
        return
    }

    sorted := times
    slice.sort(sorted[:])
    fps := 1.0 / sorted[low_index]
    sustained := fps >= sustain * target
    count := len(sprites)
    if trace {
        fmt.eprintfln("TRACE count=%d fps=%.2f sustained=%v verifying=%v", count, fps, sustained, verifying)
    }

    if verifying {
        verify_fps[verify_done] = fps
        verify_done += 1
        if verify_done < verify_windows {
            set_count(count)
            return
        }
        slice.sort(verify_fps[:])
        median := verify_fps[verify_windows / 2]
        verify_done = 0
        if median >= sustain * target {
            report(count, median)
        } else if count <= min_count {
            report(0, median)
        } else {
            set_count(max(count - count / verify_step, min_count))
        }
        return
    }
    if sustained {
        fails = 0
        lo = count
    } else if fails + 1 < confirm_fails {
        // One bad window must not pin the ceiling. Once hi is set the search
        // can never rise above it again, so a single startup hitch, scheduler
        // hiccup or thermal blip permanently confines the run to a count the
        // machine beats comfortably -- and the verify pass, which only
        // re-checks lo, cannot detect it. Re-measure the same count and
        // believe the failure only if it repeats.
        fails += 1
        set_count(count)
        return
    } else {
        fails = 0
        hi = count
    }
    if !sustained && count <= min_count {
        report(0, fps)
        return
    }
    if sustained && count >= max_count {
        verifying = true
        set_count(count)
        return
    }
    if hi == 0 {
        set_count(count * 2)
    } else if lo == 0 {
        set_count(max(count / 2, min_count))
    } else {
        rounds += 1
        if rounds > refine_rounds {
            verifying = true
            set_count(lo)
            return
        }
        set_count((lo + hi) / 2)
    }
}
MainLoopStartupCallback :: proc "c" () {
    context = runtime.default_context()

    class.Sprite2D_Init()
    class.Node2D_Init()
    class.Node_Init()
    class.OS_Init()
    class.DisplayServer_Init()
    class.SceneTree_Init()
    class.ResourceLoader_Init()
    os_obj = gdAPI.GlobalGetSingleton(Classes.GDClass_StringName_get(.OS))

    cache_mode: Classes.ResourceLoader_CacheMode = .CACHE_MODE_REUSE
    texture = Toxin.loadResource("res://icon.svg", "Texture2D", &cache_mode)

    // Target the screen refresh rate where one is known (mobile); headless
    // desktop reports -1 and keeps the fixed 60 fps target.
    ds := gdAPI.GlobalGetSingleton(Classes.GDClass_StringName_get(.DisplayServer))
    screen: GDW.Int = -1
    refresh := class.DisplayServer_screen_get_refresh_rate(ds, &screen)
    if refresh > 0 {
        target = f64(refresh)
    }

    scene_tree_obj = Toxin.getMainLoop()
    root = Toxin.getRoot()
    scene := Toxin.get_current_scene()

    //A scene is not added when running editor mode unless there is already a default scene. Check for the scene before trying to add the child to it.
    if scene != nil {
        trace = os.get_env_alloc("SPRITEBENCH_TRACE", context.allocator) != ""
        // Optional search seed (runner knob, not part of the metric): skips
        // the low ramp when a prior run already bracketed the answer.
        n := start_count
        if s := os.get_env_alloc("SPRITEBENCH_START", context.allocator); s != "" {
            if v, ok := strconv.parse_int(s); ok {
                n = clamp(v, min_count, max_count)
            }
        }
        set_count(n)
    } else {
        done = true
    }
}
