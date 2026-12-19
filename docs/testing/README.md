See [M4.md](M4.md) for the current Val Sera drive and verification commands.

For M3 commands and physical acceptance, see [M3.md](M3.md).

For the M2 build see [M2.md](M2.md). The historical M0 and M1 results below apply only to those builds.

# M0 reproduction
Run in repository root with Godot 4.8-stable standard on PATH.

    godot --headless --path game --import
    godot --headless --path game -s check.gd
    godot --headless --path game --fixed-fps 60 -- --smoke
    mkdir -p out
    godot --headless --path game --export-pack 'Windows Desktop' ../out/Ghatline.pck
    godot --headless --main-pack out/Ghatline.pck --fixed-fps 60 -- --smoke

On Linux all passed. The acceleration tolerance checks drift across tick rates only. Check for GHATLINE_SMOKE with camera=true, z=-14.39833 and zero exit. For a visual run use godot --path game and the controls in tools/PLAY.txt.

Run bash tools/build.sh on Ubuntu for the full export. This requires network access to GitHub for editor, templates and notices. The local Windows export failed at missing windows_release_x86_64.exe and windows_debug_x86_64.exe. Hosted smoke uses a headless Windows process. Review the separate Mesa image for framing and clipping. Only a real Windows launch verifies driver and input.
M0 passed in runs 50110457168 and 50110660293. Mesa capture confirms scene framing only. The fixed clock and startup FPS counter must never be used to rate hardware.

## M1
Run godot --headless --path game -s ../tools/session.gd from repository root. SESSION_PASS verifies all three requested viewport sizes, starting, changing camera, pausing, resuming and resetting. It cannot verify visible fullscreen or physical keyboard latency.
