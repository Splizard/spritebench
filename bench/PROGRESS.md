Progress: the set with everything at its newest version
========================================================

Versions: `versions.env` and the project files it names. Results:
`../results/2026-12-29/`. The published `csv/` and README still show July.

| Platform | State |
|---|---|
| Windows (Surface) | **Done**: all eight languages, five passes each |
| Linux | Not started. Pins moved, image not built |
| Web | Not started. Same image as Linux |
| macOS | Not started. Pins moved, nothing built |
| Android | Not started. APKs come from the Linux image |
| iOS | Not started. Builds on the Mac |

**Windows, next run**: set the versions and a new `SET` name in `versions.env`,
then `./run-windows.sh --repeats 5`. The numbers above came from the scripts before
that change. The new ones ran on the Surface on 30 December: they installed the
whole set and measured Swift at 21,680, 22,500 and 22,187, in line with the set.
Not yet tried through them: the other seven languages, and building Swift from
nothing (its build was copied in).

After a new set is unpacked, wait some ten minutes before measuring. Windows
indexes the new files, and a pass during that gave 15,933.

What each other platform still needs, found by reading the scripts; none of it was run.

**Linux**
- `Containerfile`: the Odin download will fail. The release file is called
  `odin-linux-amd64-dev-2026-12a-christmas.tar.gz`, the script leaves out
  `-christmas`.
- `Containerfile`: Rust is "newest stable" and .NET "newest 10.0", not the exact
  versions of the Windows set.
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
- Rust builds from gdext `master`, because 0.4.5 did not load there. The fix
  (#1574, April) is older than 0.5.6 (November), so the release should do.
- The phone has to be unfolded and unlocked, with a long cooldown.

**iOS**
- `run_ios_remote.sh`: both C++ builds need `api_version=4.8`, or godot-cpp stops.
- Swift stays at 0 on the iPhone 8: SwiftGodot needs iOS 17.
