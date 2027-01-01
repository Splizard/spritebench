Galaxy S10, measured on 30 and 31 December 2026
===============================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Samsung Galaxy S10 (SM-G973F, Exynos 9820), Android 12, plugged in and fully
charged.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Go | **48,125** | 45,704 | 48,750 |
| Odin | **41,250** | 19,843 | 41,875 |
| C++ | **37,500** | 34,863 | 38,125 |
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
| Odin | built for Android 10 or newer |
| C# | the project targets .NET 10 (Godot's editor moved it there) |
| Go | graphics.gd `346a3e2c4`, with the fast callbacks (fastcb) |

How it was measured
-------------------

- The languages took turns, and each pass began with the next one. Before every run
  the phone rested for 90 seconds or longer, until the battery was at 35 °C or less.
- Before every run the phone was checked to be idle (1 to 5% busy). Android reported
  no slowing down for heat at the start of any run.

- Go ran on 31 December, in turns with C++ and nothing else, so the phone was cooler: 29
  to 32 °C, not 35. C++ held 35,157 then (33,510 to 37,500), less than the day before, so
  Go's gain is not from that. The order in each pass was not as even as in the set: C++
  went first in three of the five.
- Odin ran on 2 January 2027 with newer bindings, by itself, and the phone was cooler: 29
  to 32 °C.

How to read it
--------------

- The search starts at 20,000 sprites. Odin, C++ and Go hold that at once, and
  their passes agree well, but for one of Odin's: it missed 20,000 at the first step,
  after which the search cannot go above that, and ended at 19,843. Cause unknown.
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

Odin's two versions
-------------------

Same phone, same benchmark, five passes each. In `passes.csv` the older one is
"Odin (9b4652e)". Only the bindings changed, and what the benchmark's own code needed to
run with them.

| Bindings | Median | Range |
|---|--:|--:|
| Toxin `9b4652e` and Godot_Odin_Binds `958d411`, both of February 2026 | 39,258 | 39,258 to 41,250 |
| Toxin `32b37cf` of 24 October 2026 | 41,250 | 19,843 to 41,875 |

Apart from the low pass the two give nearly the same numbers.

Go's two versions
-----------------

Same phone, same benchmark. In `passes.csv` the older one is "Go (a653b385)".

| graphics.gd | Sprites | |
|---|--:|---|
| `a653b385dbef`, the set's first | 21,973 | 20,801 to 23,125, five passes on 30 December |
| `e03f5341f`: the fast way into and out of Go is on for Android too | 30,000 | 28,418 to 30,625, six runs that evening, other scripts |
| `346a3e2c4`: with the list | 48,125 | 45,704 to 48,750, five passes on 31 December |

That the list is in use was checked with an app that logs it: 19,979 of 20,001 nodes
were processed from it two seconds after the start.
