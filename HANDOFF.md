# M1 · feat/m1-game-foundation
Last verified integration aedc0e7496f8d425a8d45a2ef0024437b41e7b69. M0 Windows x64 build and smoke passed on Actions run 50110660293. See docs/testing/README.md for commands, tools/PLAY.txt for keys, docs/adr/001-engine.md for Godot decision. M0 uses game/pass.gd and game/motion.gd with simple planar motion, no collisions. Next add graphics and session menu, driver view, improve compact hatch and retest CI. Require physical owner drive before M2.
Menu and cockpit implemented. Verified M1 base 62d5787. Next inspect three CI frames and test pause and resolution changes.
Verified 9989e3d menu and three rendered views. Improved tree silhouettes, steering feedback and dashboard coverage. Local session and smoke passed. Next check new run and await physical test per docs/benchmarks.

## Owner drive pending · PR #2
Verified playable revision 81257a9dbbf446b2bf2e4a6501d7b183d5ac72f7 on feat/m1-game-foundation. All 28 source and documentation blobs matched. Actions 50111385066 passed packaging, session tests, Mesa capture and Windows headless smoke. Reviewed all three frames. ZIP 17142077644 passed integrity check, PE x64 verified and downloaded PCK reproduced z=-14.39833 m.
SHA256 60292ecca2c9d5f08cf20f3d41065221db0b692e8ff820fc5c20dc7e30e09013
Next collect the physical drive report per docs/benchmarks/README.md. Address any startup, driver or input issues before integrating M1. The CI capture FPS is meaningless. No owner measurements yet.
