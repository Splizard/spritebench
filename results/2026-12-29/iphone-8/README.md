iPhone 8, measured on 30 and 31 December 2026
=============================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. iPhone 8 (iPhone10,1), iOS 16.7.16, plugged in and fully charged.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Go | **78,125** | 73,829 | 79,375 |
| Odin | **61,524** | 59,766 | 63,750 |
| C++ | **52,735** | 52,149 | 54,375 |
| Rust (disengaged) | **31,875** | 30,176 | 31,875 |
| C# | **28,437** | 26,368 | 29,062 |
| GDScript | **21,562** | 19,922 | 21,562 |
| Rust (balanced) | **15,000** | 15,000 | 15,468 |
| Swift | **0** | | |

Swift's 0 means that it cannot run here: SwiftGodot needs iOS 17, and the
iPhone 8 stops at iOS 16.

![Chart](chart.svg)

`passes.csv` has every pass, `summary.csv` the table above. Both and the chart
are made by `bench/assets/make_set.py` from the runner's raw files.

Versions
--------

Godot 4.8-stable (6b1d9928d) for every language, apps built with Xcode 27.2.
The other versions are those of the Windows set one folder up, with these
differences:

| Language | On the iPhone |
|---|---|
| Odin | built for iOS 15 or newer |
| C# | the project targets .NET 10 (Godot's editor moved it there), compiled ahead of time |
| Go | graphics.gd `346a3e2c4`, with the fast callbacks (fastcb) |

How it was measured
-------------------

- The languages took turns, and each pass began with the next one, so that no
  language always had the coolest phone. 90 seconds of rest before every run.
- The battery went from 32.3 to 35.9 °C over the 100 minutes. C++ and Odin did
  not get slower as it warmed up.
- The apps were started without a debugger attached.
- Go ran on 31 December, in turns with C++ and with the same Go app that had its list
  turned off. The battery went from 27.1 to 32.6 °C, cooler than the day before. C++ held
  55,000 then (52,149 to 56,250), so the phone may have been a little faster, by less
  than what sets Go apart.
- Odin ran on 2 January 2027 with newer bindings, by itself. The battery went from 28.7
  to 31.4 °C.

How to read it
--------------

- A phone lowers its processor's speed when an app leaves it time, which can cost
  the languages below 20,000 some sprites (see the Galaxy S10). iOS does not show
  that speed, so it was not checked here; the passes do agree well.
- One trial round before the first set, with 30 seconds of rest, gave Odin (older
  bindings) 59,766, C++ 51,563, Go 44,375, Rust 31,875 and 15,000, C# 27,812 and
  GDScript 21,973. It is not part of the five passes.

Odin's two versions
-------------------

Same phone, same benchmark, five passes each. In `passes.csv` the older one is
"Odin (9b4652e)". Only the bindings changed, and what the benchmark's own code needed to
run with them.

| Bindings | Median | Range |
|---|--:|--:|
| Toxin `9b4652e` and Godot_Odin_Binds `958d411`, both of February 2026 | 63,125 | 60,938 to 63,750 |
| Toxin `32b37cf` of 24 October 2026 | 61,524 | 59,766 to 63,750 |

The ranges overlap: no difference to speak of.

Go's two versions
-----------------

Same phone, same benchmark, five passes each. In `passes.csv` the older one is
"Go (a653b385)".

| graphics.gd | Sprites | |
|---|--:|---|
| `a653b385dbef`, the set's first | 43,360 | 41,200 to 50,625, on 30 December |
| `346a3e2c4` with the list off (`GDDEBUG=noneighbours`) | 55,625 | 52,735 to 56,250, on 31 December |
| `346a3e2c4` | 78,125 | 73,829 to 79,375, on 31 December, the same app |

The older one's third pass (50,625, the others 41,200 to 44,375) was higher than the other
four, and nothing in the log said why. It counts.
