Mac mini, measured on 30 and 31 December 2026
=============================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Mac mini (M4, 4 fast and 6 slow cores, 16 GB), macOS 27.0.1, headless.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Go | **206,250** | 201,563 | 215,000 |
| Odin | **206,250** | 192,188 | 210,000 |
| C++ | **182,500** | 173,438 | 185,000 |
| Rust (disengaged) | **127,500** | 120,704 | 130,000 |
| C# | **112,500** | 110,000 | 121,250 |
| Rust (balanced) | **93,750** | 87,891 | 96,250 |
| Swift | **80,860** | 79,375 | 83,204 |
| GDScript | **70,313** | 70,313 | 75,000 |

**Go's number is with a graphics.gd that is not published yet**, and which calls the
`Process` of neighbouring nodes from a list of its own, in a project without GDScript.
In the other languages Godot calls each node. The benchmark's Go code is the same.
With the version of the rest of the set Go held 136,250; see "Go's two versions".

![Chart](chart.svg)

`passes.csv` has every pass, `summary.csv` the table above. Both and the chart
are made by `bench/assets/make_set.py` from the runner's raw files.

Versions
--------

Godot 4.8-stable (6b1d9928d) for every language. The other versions are those of the
Windows set one folder up, with these differences:

| Language | On the Mac |
|---|---|
| C++ | Apple clang 21.0.0, SCons 4.11.1 |
| Go | graphics.gd `346a3e2c4` (branch `overhead`, not published), with the fast callbacks (fastcb); Go 1.27.5 built from its source |

How it was measured
-------------------

- The languages took turns, and every other pass went through them backwards. The
  Mac had nothing else to do.
- The tools were in folders of their own and nothing was installed. `setup_macos.sh`
  was not used, and still has the faults that `PROGRESS.md` lists.
- C# and Swift ran an hour after the others, when their tools had been downloaded.
  C++ and Go ran five more passes right after them, which are marked "check" in the
  files: C++ held 180,469 then and 182,500 before, so the two sessions compare.

- Go ran on 31 December, in turns with C++ and the older Go. C++ held 190,000 then
  (173,438 to 200,000), 182,500 and 180,469 the day before. So the Mac may have been a
  little faster, by less than what sets Go apart.

How to read it
--------------

- **Go and Odin** have the same median and their ranges overlap: neither is ahead. They
  did not run in the same session.
- **Odin** is above C++ in every pass. Why was not looked into.

Go's two versions
-----------------

Same Mac, same benchmark, five passes each. In `passes.csv` the older one is
"Go (a653b385)".

| graphics.gd | 30 December | 30 December, again | 31 December |
|---|--:|--:|--:|
| `a653b385dbef`, as in the Windows set | 136,250 | 127,735 | 136,250 |
| `346a3e2c4`, with the list | | | 206,250 |

The version just before the list (`e03f5341f`) held 134,180 (131,250 to 141,250) over ten
passes, against 128,321 for the older one: nearly all of the gain is the list.
