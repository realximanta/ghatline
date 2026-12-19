# What is redistributed in the Windows candidate?

| Component | Origin and role | Terms / evidence |
| --- | --- | --- |
| Godot standard 4.8-stable x64 release export template (`Ghatline.exe`) | [Official binary release](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable); unmodified template, separate game pack. | Godot is MIT-licensed. `LICENSE.txt` is its license, `AUTHORS.md` its credit list; `COPYRIGHT.txt` is its component-level notice inventory, **not** a claim that every listed library is linked in this particular template. All three are shipped from [the matching Godot source tag](https://github.com/godotengine/godot/tree/4.8-stable). |
| GHATLINE game pack (`Ghatline.pck`) | First-party game code, procedural meshes and synthesized audio; two registered project-generated raster textures. Regeneration and provenance: `ASSETS.md`. | Godot's MIT license does **not** license the game's own art or source. This revision has no project-wide public redistribution license. These playtest materials do not grant one. The reference games contributed no assets. |
| `GhatlineWheel.exe` | First-party helper compiled from `tools/windows/wheel_feedback.cpp` against the Windows SDK. Uses Windows.Gaming.Input; a driver, SDK, editor or separate runtime installer is **not** packed in this ZIP. | Microsoft C++/WinRT and statically linked MSVC runtime code are subject to the applicable Microsoft toolchain terms, not automatically the game's or Godot's license. Before a public release, record the build-tool version and confirm applicable [Visual Studio terms](https://visualstudio.microsoft.com/license-terms/) and [redistribution guidance](https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files). |
| Windows APIs, graphics and device drivers | Supplied by Windows / installed hardware drivers, not by this package. | The audit records directly imported Windows DLL names. This inventory is not a full runtime trace or an endorsement of external drivers. |

**Build-only:** the Linux Godot editor, export template archive, Python, Git, GNU
binutils and CI runners are tools used to prepare/check the package, not files
the player installs. The optional native helper is built on Windows. Do not
bundle vendor drivers or a toolchain under these notices.

**Reproduce as a maintainer:** run `python3 tools/m14_audit.py --source-only`
from the checkout. On the Linux packaging host, after staging the exact two
Windows programs, game pack, register and published-form docs, run
`python3 tools/m14_audit.py --package-dir out`. A mismatch against the pinned
Godot executable/notices, an unreviewed native dependency or new imported asset
blocks the dependency manifest. The manifest records the source revision and
hashes; the archive's packaging checks cover the remaining distribution files.
When updating Godot or adding media, review upstream notices and provenance
first, then update the pins and inventories deliberately.

This is a scoped inventory; it is not a security certification, a hardware test,
or approval to release. See [Godot's license summary](https://godotengine.org/license/)
for the distinction between the engine's license and the game's content.
