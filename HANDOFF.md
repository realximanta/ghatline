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
