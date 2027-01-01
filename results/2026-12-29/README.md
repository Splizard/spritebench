Results of 29 December 2026: Windows, everything at its newest version
======================================================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Surface Pro 6 (Core i7-8650U, 8 GB), Windows 11, headless.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Go | **47,461** | 46,875 | 48,047 |
| Odin | **39,687** | 37,500 | 40,625 |
| C++ | **36,329** | 32,960 | 37,500 |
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
| Odin | dev-2026-12a (0cb00f8) | Toxin `32b37cf` of 24 October 2026, its class files made from Godot 4.8 |
| Go | 1.27.5, with the fast callbacks (fastcb) | graphics.gd `54e807363` of 31 December |
| C# | .NET SDK 10.0.405, project targets .NET 8 | Godot.NET.Sdk 4.8.0 |
| Rust, both | 1.101.0 (4fe83d837) | gdext 0.5.6, built for the Godot 4.6 API (its default) |
| Swift | 6.4.4 | SwiftGodot 0.99.2, `d485324806b2` |
| GDScript | | |

"Balanced" is gdext's default set of safety checks, "disengaged" has them off.

How to read it
--------------

- The search moves in fixed steps, and each time its final check fails it goes
  down 6%. A difference of one such step between two passes means little.
- **Go** ran on 31 December, in turns with C++, which held 37,500 then (36,329 to
  39,687) and 36,329 two days before. Every pass of Go is above every pass of C++.
- **Odin** ran on 2 January 2027, by itself, where the first set's languages took turns.
- **Rust balanced** is the least steady (14,421 to 19,843). In the first and last
  pass the search found about 17,500 and the final check then failed two and
  three times, so a few slow frames decide its number. Cause unknown.
- **C++** was measured right after 8 to 12 minutes of compiling in every pass,
  because the script rebuilt godot-cpp each time. The others were not. It may
  have cost C++ something; the script no longer does it.
- Swift was run by itself after the others, the same night, with the same tools.
  A trial by hand just before gave 23,125; it is not one of the five passes.

Odin's two versions
-------------------

Same machine, same benchmark, five passes each. In `passes.csv` the older one is
"Odin (9b4652e)". Only the bindings changed, and what the benchmark's own code needed to
run with them.

| Bindings | Median | Range |
|---|--:|--:|
| Toxin `9b4652e` and Godot_Odin_Binds `958d411`, both of February 2026 | 35,157 | 34,571 to 35,937 |
| Toxin `32b37cf` of 24 October 2026 | 39,687 | 37,500 to 40,625 |

Every pass with the newer bindings is above every pass with the older ones.

Go's three versions
-------------------

Same machine, same benchmark, five passes each. In `passes.csv` the older ones are
"Go (a653b385)" and "Go (636d7f376)". C++ took turns with Go in each of these runs.

| | 29 December | 31 December | 31 December, evening |
|---|--:|--:|--:|
| graphics.gd `a653b385dbef` | 26,368 (22,852 to 27,812) | 26,954 (26,660 to 28,750) | |
| graphics.gd `636d7f376` | | 31,641 (30,762 to 33,750) | |
| graphics.gd `54e807363` | | | 47,461 (46,875 to 48,047) |
| C++ | 36,329 (32,960 to 37,500) | 38,437 (35,157 to 38,437) | 37,500 (36,329 to 39,687) |

`54e807363` asks for the memory of the next nodes ahead of time on Intel and AMD
processors, as it already did on Apple's.

One pass of the older version, on the 29th, held only 22,852: the search itself stopped
lower. Nothing in the logs or in Windows' event log says why.
