# GHATLINE M14 — Windows release preparation

- Baseline: `feat/m13-optimization-qa`. Milestone candidates are parallel work delivered in a dependency-ordered PR stack. No merge or release without owner approval.
- Implemented: Standalone portable archive with exact source identity, required notices, dependency inventory and file-integrity manifest; original asset audit and native clean extraction/relaunch test.
- Verification: 14 archive tests and 10 audit policy tests passed locally; CI validates the exact Windows ZIP, clean launch and preserved saved Career.
- Pending: The owner tests M12, M13 and M14 separately. Physical wheel and HD 4600 timings and separate release approval are not provided by hosted CI.
- The owner intends to test each milestone’s Windows ZIP individually after its checks pass. No individual pre-build playtest gate was requested for these three milestones. Do not infer physical hardware compatibility or publish an official Windows release.

## Android M1 — touch drive
- Development branch: `feat/android-m1-touch-drive`; base is current `main`, containing the verified Windows `v1.0.0` source. Windows release assets are not modified.
- Android and explicit desktop preview flag `--android-m1` activate `game/android_touch.gd` in the existing pass. It owns touch pointers and the compact Android HUD; the original physics consumes its sampled controls.
- Build/test entry point: **Android playtest** Actions job. Local engine test: `godot --headless --path game --fixed-fps 60 --script "$PWD/tools/android_m1_test.gd" -- --android-m1` with a fresh user-data directory.
- Next gate: inspect the signed ARM64 APK produced by CI and obtain the owner's touchscreen/performance report. Do not merge or publish this Android playtest without approval.

- First CI run 50601605540 passed both driving checks and SDK setup; Android export required the explicit ETC2/ASTC import setting, now enabled. Repeat the full export and Windows regression checks on this revision.

- CI exported and signed the first ARM64 APK, but the log gate correctly rejected missing launcher art. Added the original mountain icon before repeating Android verification.

## Android M2 — driving fidelity
- M1 completed its physical playtest per owner report. The M2 branch is stacked directly on tested M1; the Windows release stays unchanged.
- Adds speed-sensitive progressive touch steering and ramped pedals, three phone graphics presets in the original Compatibility renderer, late-afternoon lighting, and original RPM/load/surface audio. No network permission or release signing key.
- Continue with the Android playtest workflow and the phone acceptance steps in `docs/testing/android-m2.md`. CI simulation is not Mali performance or speaker quality evidence. Await explicit merge/publish approval.

## Android M3 — visual fidelity
- The M2 physical test passed per owner. PR #26's Android CI passed; its independently failing Windows package audit lacked the documented Android SVG. The fix pins that exact file and keeps the strict audit.
- M3 is a separate draft based on Android M2. It keeps the M2 touch profile and audio, adds a mobile-only scene/HUD pass, and uses a separate package ID so the owner can compare M2 and M3 side by side.
- Run Android Playtest CI and use docs/testing/android-m3.md for the physical gate. Do not merge or publish without approval.

## Android M4 — Alpine realism and touch gameplay
- The owner passed M3 on the vivo Y11 5G but requested a larger visual jump.
  M4 is draft PR #28 on the tested M3 branch, not a change to the Windows release.
- Independent engine review retained Godot 4.8 Compatibility. A renderer or
  engine change is not required for the new road cut, textures, cloud sky,
  relief, car finishing or audio. CC0 asset sources and exact hashes are in
  ASSETS.md and its linked provenance files.
- Android supports the shared garage, region and game mode selection, weather
  and Val Sera traffic controls, driving instruments, walking, routes, fuel
  and repair without a keyboard. Adapt Windows behavior, not Windows-only FFB.
- Use Android playtest CI to compare both views at two matched Val Sera
  positions; verify the signed ARM64 package and no INTERNET permission.
  Keep 30 FPS a target pending the actual phone run.
- For the vivo acceptance route, see docs/testing/android-m4.md. Do not merge,
  tag or publish unless the owner explicitly approves.

## Android M5 — Alpine art overhaul
- The owner rejected the cartoon-like M4 shapes after reviewing matched frames.
  Work from the Android M4 merge, not main (which only contains Android M1).
  M5 uses a separate Android playtest package; no merge, tag or publication.
- Batch 1: shape the terrain outside the existing road and gravel footprint;
  add varied trees and roadside materials. Batch 2: reshape car silhouettes
  while preserving wheels, pivots and the driving simulation. Batch 3: finish
  lighting/materials across presets. Batch 4: matched rendered comparisons,
  regression tests and signed Android packaging; iterate if checks expose issues.
- Compare fresh captures from the original spawn, village, bend and overlooks.
  Keep camera and quality matched, and do not infer device FPS from CI.
- The first signed checkpoint passed CI and exposed flat fir silhouettes, a
  black terrain bank and overstrong tar repair lines in the rendered frames.
  The follow-up uses masked needle clusters in the same mesh budget, fixes
  the Android-only terrain normal orientation, softens the road material and
  removes the Kaveri's duplicate flat undertray. Other cars retain their own
  silhouettes and receive a mobile-only material finish.
- Re-run the Android playtest and Windows Compatibility workflows on the
  exact revision. Inspect the matching captures and signed APK before sending.
