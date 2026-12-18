# M5 · feat/m5-traffic · draft PR #6

M4 was owner-tested and merged in dev/ghatline at 0c8c53a. M5 uses that base. Main, tags and releases were not changed. See docs/testing/M5.md for the physical-PC checklist.

Godot 4.8 Compatibility. Run `bash tools/build.sh`; it runs the original physics/session/cockpit/world/streaming/lap checks, the road-rule suites and playable-scene integration, then exports the Windows build. The CI Windows job smoke-tests the packaged exe and PCK.

- Traffic modules manage bounded simulated main-road and gravel-route traffic, with off/light/medium/busy settings and a pooled renderer.
- The Larch side road is driveable; its junctions have physical markings, signs and lights. Ambient AI uses the main and gravel routes, not the Larch connector.
- Directional limits drive the signs, NPC rules and HUD. Optional warnings and fines are local gameplay feedback. No full police, economy or vehicle collision/damage simulation is included.
- Real Windows hardware, FPS and steering performance still need owner validation; neither headless testing nor a packaged smoke establishes that acceptance.
