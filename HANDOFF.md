# M6 · feat/m6-weather · draft PR #7

Base: M5 merged in 2b3b75c after the owner tested it on Windows. Previous M6 checkpoint: 303f4b2. No merge, tag or release.

Godot 4.8 Compatibility. Run `bash tools/build.sh` for the original regression suites, M6 weather model, wet/snow/ice braking, sky, precipitation, audio and playable-scene tests, cold drive smoke and Windows export. See docs/testing/M6.md for physical PC validation.

- Weather is offline and advances with game time, with selectable presets, start time, day length and a Weather FX toggle in the pause menu.
- Fog, sun, sky and fixed-cost precipitation are separate from M5's terrain. Wetness, snow and freezing temperatures affect grip; traffic adapts without changing the posted speed limit.
- Weather ambience uses procedural audio. The V12-style engine preset is not part of M6. Engine thermals and deeper wear belong to M7.
- Verify visual and audio quality on the owner's PC after downloading the exact-head Windows package. Do not infer physical FPS from CI.
