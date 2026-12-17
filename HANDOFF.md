# M3 · feat/m3-cockpit
Verified PR #3 integrated in dev/ghatline 3abc0b925b47892c89dc76642557cb6ad98d9409. Owner reports PC test complete, no measurements. M2 baseline reproduced in Godot 4.8 using docs/testing/M2.md (22 checks, session, z=-9.416278). Run bash tools/build.sh for export. Next connect cockpit, ignition and controls to game/pass.gd and the existing dynamics solver. No changes to main or release.
Verified 09a15e1. game/equipment.gd implements switches, real rear cameras, lamps and procedural sound. Godot --check-only passed. Next wire player input and instruments, check cockpit render and audio.
Verified 36178ac. Cockpit cluster and gamepad wired. Smoke and prior session regression passed. Next inspect Mesa and add ignition-through-shutdown tests.
