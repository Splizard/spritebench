Web, measured on 1 January 2027
===============================

The most sprites each language holds at 60 fps in a browser. Five passes each,
nothing left out. Desktop PC (Ryzen 9 5900XT), headless Chromium 159.0.8154.112.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| C++ | **77,344** | 70,313 | 85,000 |
| Go | **75,000** | 70,313 | 82,500 |
| Rust (disengaged) | **41,250** | 38,086 | 41,875 |
| Rust (balanced) | **30,469** | 29,297 | 33,125 |
| GDScript | **24,062** | 23,145 | 25,000 |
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
| Go | graphics.gd `55e60c64e`, with its own web template of Godot 4.8 |
| Rust, both | nightly of 28 December 2026 and gdext `3e8e8b03`: 0.5.6, the release, does not build for the web |

GDScript's template has no threads, which is Godot's default for a web export. The
others' have.

How it was measured
-------------------

- `bench/run.sh`, every other pass backwards. The browser draws nothing
  (`--disable-render-loop`): without a graphics card it would be the drawing that
  sets the number.
- The first run, on 31 December, had an older graphics.gd and took turns with Linux. All
  languages ran again once Go was faster, as the desktop is not always equally fast.
  The table has the second run, and `passes.csv` both.

| | 31 December | 1 January |
|---|--:|--:|
| Go | 23,437 (21,973 to 23,437), `360a22d25` | 75,000 (70,313 to 82,500), `55e60c64e` |
| C++ | 68,555 (62,500 to 71,485) | 77,344 (70,313 to 85,000) |
| Rust (disengaged) | 38,125 (36,915 to 39,062) | 41,250 (38,086 to 41,875) |
| Rust (balanced) | 28,125 (27,812 to 30,625) | 30,469 (29,297 to 33,125) |
| GDScript | 22,266 (22,266 to 23,437) | 24,062 (23,145 to 25,000) |

How to read it
--------------

- The search moves in fixed steps, so many passes end on exactly the same number.
- **C++ and Go** overlap: neither is ahead.
