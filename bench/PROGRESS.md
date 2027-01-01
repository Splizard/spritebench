Progress: the set with everything at its newest version
========================================================

Versions: `versions.env` and the project files it names. Results:
`../results/2026-12-29/` (Windows), with a folder of its own for each other platform. `csv/`
and the front page show this set too: `csv/` has the passes that count, one file per
language and platform, and `csv/plot.py` draws the chart from them.

| Platform | State |
|---|---|
| Windows (Surface) | **Done**: all eight languages, five passes each |
| Linux (desktop, Ryzen 9 5900XT) | **Done**: eight languages, five passes each |
| Web (same desktop, headless Chromium) | **Done**: five languages, five passes each; C#, Swift and Odin are 0 |
| macOS (Mac mini, M4) | **Done**: eight languages, five passes each. Not through `run-macos.sh` or `setup_macos.sh`, see the set |
| Android (Galaxy S10) | **Done**: seven languages, five passes each; Swift is 0. Not reliable below 20,000, see below |
| iOS (iPhone 8) | **Done**: seven languages, five passes each; Swift is 0 |

**Go** was measured on 31 December with the graphics.gd of that day: `346a3e2c4` on the
Mac mini, the Galaxy and the iPhone, and `54e807363` on Linux and Windows. On the web it
was `55e60c64e` on 1 January, which is what `spritebench_go/go.mod` has. What changed in
between is not meant to change its speed on the others, and was not measured there again.

**Windows, next run**: set the versions and a new `SET` name in `versions.env`,
then `./run-windows.sh --repeats 5`. The numbers above came from the scripts before
that change. The new ones ran on the Surface on 30 December: they installed the
whole set and measured Swift at 21,680, 22,500 and 22,187, in line with the set.
Not yet tried through them: the other seven languages, and building Swift from
nothing (its build was copied in).

After a new set is unpacked, wait some ten minutes before measuring. Windows
indexes the new files, and a pass during that gave 15,933.

**Odin, 2 January 2027**: the benchmark moved from the bindings of February 2026 to
the newest Toxin (`32b37cf`, October 2026), which `scripts/odin_bindings.sh` installs
and completes for the Godot in use. The sprites and the measurement are unchanged.
Odin alone was measured again, five passes each, with nothing left out:

| | New bindings | February's |
|---|--:|--:|
| Windows (Surface) | 39,687 (37,500 to 40,625) | 35,157 (34,571 to 35,937) |
| Linux | 175,782 (127,735 to 203,907) | 157,032 (132,500 to 167,500) |
| Android (Galaxy S10) | 41,250 (19,843 to 41,875) | 39,258 (39,258 to 41,250) |
| iOS (iPhone 8) | 61,524 (59,766 to 63,750) | 63,125 (60,938 to 63,750) |

**The result folders, `csv/` and the charts still have February's numbers.** The runs are
`surface-`, `linux-`, `galaxy-s10-` and `iphone-8-odin-20270102` in `bench/results` on the
Linux machine. February's passes took turns with the other languages, these did not. On
Linux another program used one core all the time. macOS was not measured again, and
`setup_macos.sh` and a new build of the image were not tried with the new bindings.

**Linux and web, next run**: set the versions in `versions.env`, then
`./run.sh --repeats 5`. The image is 10.9 GB, and a first run compiles for about ten
minutes before it measures. Reboot first and leave the machine alone.
- Godot 4.8's editor crashes at the end of a headless import or export when the .NET
  editor, which shares its documentation cache, ran just before. The export is complete,
  so only Go noticed: `gd build` took it as failed, and Go lost its Linux passes 2 and
  4, the ones where C# comes first. gd works around it since; Godot has no fix yet.
- Rust's web build takes gdext at `GDEXT_WEB_REV`. Empty that once a release after
  0.5.6 is out.

What macOS still needs, found by reading the scripts, and what the phones showed:

**macOS**
- `setup_macos.sh` keeps what is already installed: godot-cpp stays at its old
  commit and Homebrew's Go and Odin are not upgraded. A Go older than 1.27 loses
  the fast callbacks with only a warning.
- Odin comes from Homebrew, so its version has to be checked against the set.

**Android**
- `build-android.sh` builds the APKs without the container (C# on the Mac mini),
  `run-android.sh --built` measures them. The tools are in
  `~/.cache/spritebench-phones`, put there by `scripts/fetch_phone_tools.sh`.
- Rust uses the gdext 0.5.6 release and loads fine.
- The S10 lowers its processor's speed when the search halves its first 20,000
  sprites, often so far that frames come late at the lower count too. It cost Rust
  (disengaged) about half its number and can hit GDScript; the table is in
  `../results/2026-12-29/galaxy-s10/`. Android's fixed performance mode does nothing
  on this phone. A search that starts low and climbs might avoid it; not tried, and
  it would have to be the same for all languages.
- A run stops when something else keeps the phone busy. Test loops left running
  on the S10 spoiled a first set of passes, which is not in the results.
- The Fold5 of July was not measured. It is another phone: a folder of its own.

**iOS**
- Three steps: `build-ios.sh` (unsigned, on the Mac mini), `sign-ios.sh` (a person
  with the key), `run-ios.sh` (the Mac with the iPhone, no Xcode needed).
- Swift stays at 0 on the iPhone 8: SwiftGodot needs iOS 17.
- Both Rust variants have the same bundle id, so they cannot be installed side by
  side. The runner installs and removes them one at a time.
