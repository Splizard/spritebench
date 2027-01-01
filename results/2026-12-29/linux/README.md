Linux, measured on 31 December 2026
===================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Desktop PC (Ryzen 9 5900XT, 16 cores, 128 GB), Void Linux, in a container with
Ubuntu 24.04, headless.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Go | **196,875** | 192,188 | 207,500 |
| Odin | **175,782** | 127,735 | 203,907 |
| C++ | **133,750** | 116,016 | 136,250 |
| C# | **91,250** | 89,063 | 95,000 |
| Rust (disengaged) | **81,250** | 75,000 | 88,750 |
| Swift | **56,250** | 52,735 | 58,125 |
| Rust (balanced) | **52,149** | 48,125 | 60,000 |
| GDScript | **40,430** | 37,500 | 45,000 |

![Chart](chart.svg)

`passes.csv` has every pass, `summary.csv` the table above. Both and the chart
are made by `bench/assets/make_set.py` from the runner's raw files.

Versions
--------

Godot 4.8-stable (6b1d9928d) for every language. The other versions are those of the
Windows set one folder up, with these differences:

| Language | On Linux |
|---|---|
| C++ | g++ 13.3.0 |
| Go | graphics.gd `54e807363`, with the fast callbacks (fastcb) |

Go is one executable that runs on glibc and on musl, so July's second entry for
musl is gone.

How it was measured
-------------------

- `bench/run.sh`: the languages took turns, natively and in the browser, and every
  other pass went through them backwards. The desktop was idle but not restarted.
- Go ran again right after, five passes in turns with C++, because two of its five
  passes were missing: Godot's editor crashed at the end of the export when the .NET
  editor had run just before it (`PROGRESS.md`).
- Go ran a third time that evening, with a newer graphics.gd and again in turns with
  C++. The table has those five passes for Go, and the first run for C++.
- Odin ran again on 2 January 2027 with newer bindings, by itself. Another program kept
  one of the 16 cores busy all that time.

| | First run | Second run | Third run |
|---|--:|--:|--:|
| graphics.gd | `360a22d25` | `360a22d25` | `54e807363` |
| Go | 113,672 (3 passes) | 112,500 (101,954 to 123,750) | 196,875 (192,188 to 207,500) |
| C++ | 133,750 (116,016 to 136,250) | 120,704 (114,844 to 131,250) | 123,750 (110,157 to 130,000) |

`54e807363` asks for the memory of the next nodes ahead of time on Intel and AMD
processors, as it already did on Apple's.

How to read it
--------------

- The search moves in fixed steps, and each time its final check fails it goes
  down 6%. A difference of one such step between two passes means little.
- **Go**: every pass is above every pass of the other languages, except one of Odin's.
- **Odin**'s passes are far apart: 127,735, 166,407, 203,907, 175,782 and 187,500. The
  best is above Go's median, the lowest is below C++'s. The other four are above every
  pass of C++. Why was not looked into.

Odin's two versions
-------------------

Same computer, same benchmark, five passes each. In `passes.csv` the older one is
"Odin (9b4652e)". Only the bindings changed, and what the benchmark's own code needed to
run with them.

| Bindings | Median | Range |
|---|--:|--:|
| Toxin `9b4652e` and Godot_Odin_Binds `958d411`, both of February 2026 | 157,032 | 132,500 to 167,500 |
| Toxin `32b37cf` of 24 October 2026 | 175,782 | 127,735 to 203,907 |

The ranges overlap, so how much faster the newer ones are is not settled.
