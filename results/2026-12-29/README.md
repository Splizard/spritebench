Results of 29 December 2026: Windows, everything at its newest version
======================================================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Surface Pro 6 (Core i7-8650U, 8 GB), Windows 11, headless.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| C++ | **36,329** | 32,960 | 37,500 |
| Odin | **35,157** | 34,571 | 35,937 |
| Go | **26,368** | 22,852 | 27,812 |
| C# | **24,610** | 24,024 | 25,937 |
| Rust (disengaged) | **22,812** | 21,875 | 23,125 |
| Swift | **21,387** | 19,227 | 22,187 |
| Rust (balanced) | **15,519** | 14,421 | 19,843 |
| GDScript | **12,891** | 12,497 | 14,062 |

![Chart](chart.svg)

`passes.csv` has every pass, `summary.csv` the table above. Both and the chart
are made by `bench/assets/make_set.py` from the runner's raw files.

Versions
--------

Godot 4.8-stable (6b1d9928d) for every language.

| Language | Built with | Binding |
|---|---|---|
| C++ | MSVC 14.44, scons | godot-cpp 10.0.1-stable, `7d69bf214ce5` |
| Odin | dev-2026-12a (0cb00f8) | Toxin `9b4652e`, Godot_Odin_Binds `958d411`, both of February 2026 |
| Go | 1.27.5, with the fast callbacks (fastcb) | graphics.gd `a653b385dbef` of 29 December |
| C# | .NET SDK 10.0.405, project targets .NET 8 | Godot.NET.Sdk 4.8.0 |
| Rust, both | 1.101.0 (4fe83d837) | gdext 0.5.6, built for the Godot 4.6 API (its default) |
| Swift | 6.4.4 | SwiftGodot 0.99.2, `d485324806b2` |
| GDScript | | |

"Balanced" is gdext's default set of safety checks, "disengaged" has them off.

How to read it
--------------

- The search moves in fixed steps, and each time its final check fails it goes
  down 6%. A difference of one such step between two passes means little.
- **Go**, last pass (22,852 against 26,368 to 27,812): the search itself stopped
  lower, so the machine or the game was slower for those seconds. Nothing in the
  logs or in Windows' event log says why. The pass counts.
- **Rust balanced** is the least steady (14,421 to 19,843). In the first and last
  pass the search found about 17,500 and the final check then failed two and
  three times, so a few slow frames decide its number. Cause unknown.
- **C++** was measured right after 8 to 12 minutes of compiling in every pass,
  because the script rebuilt godot-cpp each time. The others were not. It may
  have cost C++ something; the script no longer does it.
- Swift was run by itself after the others, the same night, with the same tools.
  A trial by hand just before gave 23,125; it is not one of the five passes.
