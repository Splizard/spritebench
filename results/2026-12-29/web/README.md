Web, measured on 31 December 2026
=================================

The most sprites each language holds at 60 fps in a browser. Five passes each,
nothing left out. Desktop PC (Ryzen 9 5900XT), headless Chromium 159.0.8154.112.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| C++ | **68,555** | 62,500 | 71,485 |
| Rust (disengaged) | **38,125** | 36,915 | 39,062 |
| Rust (balanced) | **28,125** | 27,812 | 30,625 |
| Go | **23,437** | 21,973 | 23,437 |
| GDScript | **22,266** | 22,266 | 23,437 |
| C#, Swift, Odin | 0 | | |

![Chart](chart.svg)

Godot has no web export for C#, and the Swift and Odin projects have none either.

`passes.csv` has every pass, `summary.csv` the table above. Both and the chart
are made by `bench/assets/make_set.py` from the runner's raw files.

Versions
--------

Godot 4.8-stable (6b1d9928d) for every language, Emscripten 6.0.12. The other versions
are those of the Windows set one folder up, with these differences:

| Language | On the web |
|---|---|
| C++ | godot-cpp 10.0.1-stable, `7d69bf214ce5`, built with Emscripten |
| Go | graphics.gd `360a22d25` (branch `overhead`, not published), with its own web template of Godot 4.8 |
| Rust, both | nightly of 28 December 2026 and gdext `3e8e8b03`: 0.5.6, the release, does not build for the web |

GDScript's template has no threads, which is Godot's default for a web export. The
others' have.

How it was measured
-------------------

- `bench/run.sh`, in turns with Linux, every other pass backwards. The browser draws
  nothing (`--disable-render-loop`): without a graphics card it would be the drawing
  that sets the number.

How to read it
--------------

- The search moves in fixed steps, so many passes end on exactly the same number.
- **Go and GDScript** overlap: neither is ahead.
