Galaxy S10, measured on 30 December 2026
========================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Samsung Galaxy S10 (SM-G973F, Exynos 9820), Android 12, plugged in and fully
charged.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Odin | **39,258** | 39,258 | 41,250 |
| C++ | **37,500** | 34,863 | 38,125 |
| Go | **21,973** | 20,801 | 23,125 |
| GDScript | **10,840** | 10,254 | 11,093 |
| Rust (disengaged) | **8,370** | 4,650 | 9,921 |
| C# | **7,734** | 7,265 | 7,890 |
| Rust (balanced) | **6,958** | 1,682 | 8,984 |
| Swift | **0** | | |

Swift's 0 means that it cannot run here: SwiftGodot has no Android version.

**Below 20,000 the order is not reliable on this phone**, and Rust (disengaged) is
clearly too low; see "How to read it".

![Chart](chart.svg)

`passes.csv` has every pass, `summary.csv` the table above. Both and the chart
are made by `bench/assets/make_set.py` from the runner's raw files.

Versions
--------

Godot 4.8-stable (6b1d9928d) for every language, apps built with Android NDK r28b.
The other versions are those of the Windows set one folder up, with these
differences:

| Language | On the Galaxy |
|---|---|
| Odin | built for Android 10 or newer; the bindings needed a small repair, since replaced with newer ones |
| C# | the project targets .NET 10 (Godot's editor moved it there) |
| Go | graphics.gd `a653b385dbef`, with the fast callbacks (fastcb) |

How it was measured
-------------------

- The languages took turns, and each pass began with the next one. Before every run
  the phone rested for 90 seconds or longer, until the battery was at 35 °C or less.
- Before every run the phone was checked to be idle (1 to 5% busy). Android reported
  no slowing down for heat at the start of any run.

How to read it
--------------

- The search starts at 20,000 sprites. Odin, C++ and Go hold that at once, and
  their passes agree well.
- The others do not, and the search halves the count. With less to do, the phone
  lowers its processor's speed, often too far, and then frames come late at the
  lower count as well. How far it goes differs from run to run. It is the phone's
  power saving, not heat: it was allowed 2.7 GHz and went as low as 1.1, and in one
  run it moved the game to a slower core.
- Test runs outside the five passes, with the speed noted every second, show what
  that costs:

  | Language | Five passes | Test runs near full speed | Test runs slowed down |
  |---|--:|--:|--:|
  | Rust (disengaged) | 4,650 to 9,921 | 17,030, 17,656, 18,750 | 9,375 and 0 |
  | Rust (balanced) | 1,682 to 8,984 | 8,423 | |
  | C# | 7,265 to 7,890 | 7,178 | |
  | GDScript | 10,254 to 11,093 | | 6,368 |

  So C#'s number is about right, Rust (balanced) is worth its better passes, and Rust
  (disengaged) about twice what the table says. GDScript was steady in the passes,
  but it was never seen at full speed throughout, so it may be too low too.
- The table still shows the five passes and nothing else: this is what the phone does
  when it is left alone. Android's fixed performance mode had no effect on it.
- Noting the speed is itself a little work for the phone and may keep it faster.
