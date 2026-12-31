Linux, measured on 31 December 2026
===================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Desktop PC (Ryzen 9 5900XT, 16 cores, 128 GB), Void Linux, in a container with
Ubuntu 24.04, headless.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Odin | **157,032** | 132,500 | 167,500 |
| C++ | **133,750** | 116,016 | 136,250 |
| Go | **112,500** | 101,954 | 123,750 |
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
| Go | graphics.gd `360a22d25` (branch `overhead`, not published), with the fast callbacks (fastcb) |

Go is one executable that runs on glibc and on musl, so July's second entry for
musl is gone.

How it was measured
-------------------

- `bench/run.sh`: the languages took turns, natively and in the browser, and every
  other pass went through them backwards. The desktop was idle but not restarted.
- Go ran again right after, five passes in turns with C++, because two of its five
  passes were missing: Godot's editor crashed at the end of the export when the .NET
  editor had run just before it (`PROGRESS.md`). The table has the new five.

| | First run | Second run |
|---|--:|--:|
| Go | 113,672 (3 passes) | 112,500 (101,954 to 123,750) |
| C++ | 133,750 (116,016 to 136,250) | 120,704 (114,844 to 131,250) |

How to read it
--------------

- The search moves in fixed steps, and each time its final check fails it goes
  down 6%. A difference of one such step between two passes means little.
- **C++ and Go**: C++ has the higher median in both runs, but some passes overlap, and
  the second run puts them closer than the table does.
- **Odin** is above C++ in every pass but one. Why was not looked into.
