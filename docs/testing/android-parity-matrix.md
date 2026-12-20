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

## Renderer and asset decisions

Keep the already phone-tested [Godot Compatibility renderer](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html)
for this branch. Mobile/Vulkan would need a measured A/B test on the
[4 GB vivo Y11 5G](https://www.vivo.com/in/products/param/y11-5g).
Unity URP and Unreal have mobile paths but would require revalidating the
whole driving simulation; an engine change alone does not improve art.
See [Unity's URP tuning](https://docs.unity3d.com/6000.0/Documentation/Manual/urp/configure-for-better-performance.html)
and [Unreal's mobile rendering guidance](https://dev.epicgames.com/documentation/unreal-engine/performance-guidelines-for-mobile-devices-in-unreal-engine).

The art direction is an Alpine chase scene with readable shaded rock, imperfect
asphalt, grounded tyres and several depth layers. The references are
promotional images, not measured performance targets. At Balanced, maintain
1040×468 internal rendering, one shadowed sun, bounded cull distances, optional
weather particles and mirrors off by default. Test 30 FPS / 33.3 ms on device.
