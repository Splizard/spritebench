## spritebench_Odin

# Goal
Test how impactful the FFI is on a basic parameter and redraw update.

# Dependencies
[Toxin](https://github.com/Ferinzz/Toxin), the whole repository, in Odin's shared folder:

Entry, Class Exporter, etc
import "shared:Toxin/Toxin"

Basic API, helper procedures, and builtin types
import GDW "shared:Toxin/GDWrapper"
import "shared:Toxin/GDWrapper/gdAPI"

Godot Class details and a procedure for each method. Toxin's two parsers make these from Godot's extension_api.json.
import Classes "shared:Toxin/GD_Classes"
import class "shared:Toxin/Toxin/classes"

Github Commit
Toxin: 32b37cf

`bench/scripts/odin_bindings.sh <odin-root> <godot>` does all of that.

# Run
Benchmarks were performed by running the following commands to export to a project called TopDown and run from Godot's exectuable. Adjust as needed.
Build time should be no more than 5 seconds.

```
odin build stress-test/spritebench_Odin -build-mode:dll -o:speed  -out:TopDown/bin/libgdexample.dll

C:\\Godot\\Godot_v4.6-release.exe --path ./TopDown
```
(Or whatever your Path call to Godot is)