iPhone 8, measured on 30 December 2026
======================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. iPhone 8 (iPhone10,1), iOS 16.7.16, plugged in and fully charged.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Odin | **63,125** | 60,938 | 63,750 |
| C++ | **52,735** | 52,149 | 54,375 |
| Go | **43,360** | 41,200 | 50,625 |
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
| Odin | built for iOS 15 or newer; the bindings needed a small repair, since replaced with newer ones |
| C# | the project targets .NET 10 (Godot's editor moved it there), compiled ahead of time |
| Go | graphics.gd `a653b385dbef`, with the fast callbacks (fastcb) |

How it was measured
-------------------

- The languages took turns, and each pass began with the next one, so that no
  language always had the coolest phone. 90 seconds of rest before every run.
- The battery went from 32.3 to 35.9 °C over the 100 minutes. C++ and Odin did
  not get slower as it warmed up.
- The apps were started without a debugger attached.

How to read it
--------------

- **Go**, third pass (50,625 against 41,200 to 44,375): higher than the other
  four, and nothing in the log says why. The pass counts.
- A phone lowers its processor's speed when an app leaves it time, which can cost
  the languages below 20,000 some sprites (see the Galaxy S10). iOS does not show
  that speed, so it was not checked here; the passes do agree well.
- One trial round before this, with 30 seconds of rest, gave Odin 59,766, C++
  51,563, Go 44,375, Rust 31,875 and 15,000, C# 27,812 and GDScript 21,973. It
  is not part of the five passes.
