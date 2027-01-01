Progress: the set with everything at its newest version
========================================================

Versions: `versions.env` and the project files it names. Results:
`../results/2026-12-29/` (Windows), with a folder of its own for each phone. The
published `csv/` and README still show July.

| Platform | State |
|---|---|
| Windows (Surface) | **Done**: all eight languages, five passes each |
| Linux | Not started. Pins moved, image not built |
| Web | Not started. Same image as Linux |
| macOS | Not started. Pins moved, nothing built |
| Android (Galaxy S10) | **Done**: seven languages, five passes each; Swift is 0. Not reliable below 20,000, see below |
| iOS (iPhone 8) | **Done**: seven languages, five passes each; Swift is 0 |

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
**All Odin results in this set are still from the old bindings.** Side by side on the
Linux machine, headless, six runs each while other work was going on: old 88,750 to
93,750 (median 91,953), new 89,063 to 110,157 (median 103,437). The Android app builds;
not yet tried: running it on a phone, the iPhone build, Windows, macOS and the image.

What Linux, web and macOS still need, found by reading the scripts; none of it was
run. The phones, which were, follow after that.

**Linux**
- `Containerfile` now takes the exact Rust, .NET and Odin versions from
  `versions.env`, and the right Odin file name. The image itself was not built.
- Go (musl): zig 0.17.1 and a Godot 4.8 library are already in `~/gd`.
- Reboot first and leave the machine alone: background work cost up to a third
  in July.

**Web**
- Rust builds from gdext `master` instead of 0.5.6. Try 0.5.6 first, else pin a
  commit, so that the number belongs to a version.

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
