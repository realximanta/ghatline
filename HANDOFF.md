# GHATLINE M12 — Advanced hardware controls

- Baseline: `d089a5aec895412c8beb54d2fbff4221f5f14584`. Milestone candidates are parallel work delivered in a dependency-ordered PR stack. No merge or release without owner approval.
- Implemented: Calibration profiles for wheel, separately mapped pedals and H-pattern shifter, optional mouse steering, retained keyboard/gamepad support and opt-in Windows directional feedback.
- Verification: Godot tests: 39 controller checks, 95 feedback-policy checks, 16 M11 scene checks. Windows helper compile, self-test, package startup and visual regressions are checked by CI.
- Pending: Review Windows CI and test any available real wheel/pedals/shifter on the target PC. Keyboard-only testing does not certify wheel support.
- The owner intends to test each milestone’s Windows ZIP individually after its checks pass. No individual pre-build playtest gate was requested for these three milestones. Do not infer physical hardware compatibility or publish an official Windows release.
