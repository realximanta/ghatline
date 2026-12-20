# Android gameplay parity acceptance

The approved Windows game is the behavioral reference. Reuse its simulation
rather than replacing it with an arcade clone. A feature does not count as
mobile-ready because the desktop script sits inside the APK: it needs a
reachable touch flow and a test through that flow.

| Batch | Android entry points to verify | Observable result |
|---|---|---|
| 1 · Touch controls | Wheel and arrow steering; pedal overlap; manual clutch, handbrake and gears; accessory and on-foot actions | Simultaneous controls and cancel/focus loss are safe. Walking can enter and exit a stopped car. |
| 2 · Game selection | Garage with four cars; three regions; launch or resume all five modes | Same vehicle state and mode rules as the Windows game. Changing car, map and mode cannot strand a moving or occupied car. |
| 3 · Open-world play | Weather/time, traffic/laws, navigation, route targets and facilities; on-foot passengers, fuel and repair | Touch can complete a route and a passenger trip, and reach service while preserving progression. |
| 4 · Integration | Android APK, Windows regression, screenshot comparison, package/asset provenance, performance instrumentation | Signed offline ARM64 playtest, no unsafe feature claims, playable on vivo pending owner test. |

Windows-specific helper executables, native wheel force feedback and desktop
key remapping are platform capabilities, not touch gameplay. Android gamepad
support is a separate physical-device test. Checkpoint saves are per Android
installation. Do not import a Windows profile automatically.
