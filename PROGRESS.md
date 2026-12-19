# GHATLINE status
- Completed M0. Godot 4.8 Compatibility selected, CI verified, PR #1 integrated.
- Completed M1. Owner confirmed PC launch and driving. PR #2 integrated. No numerical hardware benchmark supplied.
- M2 completed, PR #3 merged and owner PC test reported. Implemented drivetrain, four-wheel dynamics, test track and telemetry. Tested Linux solver, session and frame scheduling. See docs/testing/M2.md.
- Owner feedback on simple art and limited world led to longer road, new scenery, variable grip and suspension markers. Full streamed world remains M4.
- M3 in progress. No M2 FPS or latency figures supplied.
M3 implemented for testing. Run 50118563707 passed. Owner drive pending. Remaining limitations and reproduction in docs/testing/M3.md.
- Owner tested M3 and merged PR #4. M4 in progress. No physical benchmark figures supplied.
M4 implemented on feat/m4-alpine-world. Draft PR #5. Run 50125609773 passed. Physical performance acceptance pending. See docs/testing/M4.md.
- Owner confirmed M4 testing; PR #5 merged into dev/ghatline. M5 development proceeds in draft PR #6. No owner M4 benchmark numbers supplied.
- M5: owner confirmed Windows gameplay test and merged PR #6 into dev/ghatline at 2b3b75c.
- M6: weather components and playable integration in draft PR #7; target Windows performance still needs owner validation.

## M12 — Advanced hardware controls

- Calibration profiles for wheel, separately mapped pedals and H-pattern shifter, optional mouse steering, retained keyboard/gamepad support and opt-in Windows directional feedback.
- Godot tests: 39 controller checks, 95 feedback-policy checks, 16 M11 scene checks. Windows helper compile, self-test, package startup and visual regressions are checked by CI.
- Pending: Review Windows CI and test any available real wheel/pedals/shifter on the target PC. Keyboard-only testing does not certify wheel support.

## M13 — Optimization and QA

- Settled-cell fast path, lower-allocation navigation, opt-in render presets and profiling, validated trip save recovery, larger text and steady chase camera.
- 26 performance assertions, 28 recovery/comfort checks, 16 soak assertions over six simulated laps; no HD 4600 frame-rate measurement.
- Pending: Run a repeatable physical drive and compare the same route, resolution and weather; keep native preset as default.

## M14 — Windows release preparation

- Standalone portable archive with exact source identity, required notices, dependency inventory and file-integrity manifest; original asset audit and native clean extraction/relaunch test.
- 14 archive tests and 10 audit policy tests passed locally; CI validates the exact Windows ZIP, clean launch and preserved saved Career.
- Pending: The owner tests M12, M13 and M14 separately. Physical wheel and HD 4600 timings and separate release approval are not provided by hosted CI.
