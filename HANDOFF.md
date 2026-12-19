# GHATLINE M13 — Optimization and QA

- Baseline: `feat/m12-hardware-controls`. Milestone candidates are parallel work delivered in a dependency-ordered PR stack. No merge or release without owner approval.
- Implemented: Settled-cell fast path, lower-allocation navigation, opt-in render presets and profiling, validated trip save recovery, larger text and steady chase camera.
- Verification: 26 performance assertions, 28 recovery/comfort checks, 16 soak assertions over six simulated laps; no HD 4600 frame-rate measurement.
- Pending: Run a repeatable physical drive and compare the same route, resolution and weather; keep native preset as default.
- The owner intends to test each milestone’s Windows ZIP individually after its checks pass. No individual pre-build playtest gate was requested for these three milestones. Do not infer physical hardware compatibility or publish an official Windows release.
