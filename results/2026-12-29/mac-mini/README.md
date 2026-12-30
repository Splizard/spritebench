Mac mini, measured on 30 December 2026
======================================

The most sprites each language holds at 60 fps. Five passes each, nothing left
out. Mac mini (M4, 4 fast and 6 slow cores, 16 GB), macOS 27.0.1, headless.

| Language | Median | Lowest | Highest |
|---|--:|--:|--:|
| Odin | **206,250** | 192,188 | 210,000 |
| C++ | **182,500** | 173,438 | 185,000 |
| Go | **136,250** | 126,563 | 137,500 |
| Rust (disengaged) | **127,500** | 120,704 | 130,000 |
| C# | **112,500** | 110,000 | 121,250 |
| Rust (balanced) | **93,750** | 87,891 | 96,250 |
| Swift | **80,860** | 79,375 | 83,204 |
| GDScript | **70,313** | 70,313 | 75,000 |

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
| Go | graphics.gd `a653b385dbef`, with the fast callbacks (fastcb); Go 1.27.5 built from its source |

How it was measured
-------------------

- The languages took turns, and every other pass went through them backwards. The
  Mac had nothing else to do.
- The tools were in folders of their own and nothing was installed. `setup_macos.sh`
  was not used, and still has the faults that `PROGRESS.md` lists.
- C# and Swift ran an hour after the others, when their tools had been downloaded.
  C++ and Go ran five more passes right after them, which are marked "check" in the
  files: C++ held 180,469 then and 182,500 before, so the two sessions compare.

How to read it
--------------

- **Go** held 136,250 in the first session and 127,735 in the second, where C++ stayed
  the same. The table has the first, like all but C# and Swift. Over both, Go's median
  is 128,321, about that of Rust (disengaged): the order of those two is not certain.
- **Odin** is above C++ in every pass. Why was not looked into.

A newer graphics.gd
-------------------

Go with the changes of 30 December (`e03f5341f`, not published) ran in the same
passes: 134,180 (131,250 to 141,250) in all ten, against 128,321 (126,563 to 137,500)
for the version above. It was ahead in seven of the ten, and the ranges overlap.
