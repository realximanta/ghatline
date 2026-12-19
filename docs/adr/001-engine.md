# 001 · Windows baseline
Decision for M0: Godot 4.8-stable standard x86_64, matching templates, Compatibility (OpenGL 3.3), no plugins. Confirm actual Intel driver context creation on Windows 10 first. The Linux editor reports 4.8.stable.official.6b1d9928d. No comparative FPS or memory measurements yet.

| Candidate | Low-end and delivery tradeoff | Simulation and scale |
|---|---|---|
| Godot Compatibility | MIT notices, headless CLI, Windows and Android exports. Small dependency surface. Driver risk on legacy Intel. | Scripted mesh batches and bounded road cells. Sample input each fixed tick. Native wheel adapter later. |
| Same with GDExtension | Same GPU floor. Adds ABI, compiler and per-platform packaging tests. | Preferred upgrade for measured hot loops, custom tyres and device feedback. Batch state across boundary. |
| Unity 6 lightweight URP | Windows DX11 fallback candidate, mobile path, proprietary editor licensing and CI activation. | Additive scenes and native plugins viable. Still needs custom drivetrain and wheel support. |
| Unreal 5 scalability/DX11 | Proprietary terms, costly source builds and editor memory for 8 GB. Modern lighting excluded. | World Partition useful, Chaos tuning and separate mobile materials still required. |
| SDL + custom GL | Potentially lowest overhead and direct input timing, permissive SDL. | Would own streaming, Android lifecycle, importer, tooling, renderer and collision integration. Too much maintenance. |

For all paths test input-to-frame latency and actual force feedback on hardware. No wheel support inferred from gamepad APIs. Test 480p first, then increase load per docs/benchmarks. If GL fails, evaluate ANGLE/D3D11 before changing engines.

M0 uses an isolated planar model. For M2 evaluate Godot's integrated Jolt (MIT) as sole chassis solver with suspension forces at contact points. Compare Jolt VehicleConstraint against reference stops. Bullet (zlib) raycast vehicles are an alternative with extra bridging and tyre calibration. Chrono Vehicle (BSD-3-Clause core) offers richer tyre models for offline comparison, but adds solver, build and data costs. None bundled separately. Check optional dependency licenses before adoption. No solver supplies verified Indian-car calibration.

## Sources
- https://docs.godotengine.org/en/stable/about/system_requirements.html
- https://github.com/godotengine/godot-builds/releases/tag/4.8-stable
- https://docs.unity3d.com/6000.0/Documentation/Manual/windows-requirements-and-compatibility.html
- https://dev.epicgames.com/documentation/en-us/unreal-engine/hardware-and-software-specifications-for-unreal-engine
- https://github.com/libsdl-org/SDL
- https://github.com/jrouwe/JoltPhysics/blob/master/Docs/Architecture.md
- https://github.com/bulletphysics/bullet3
- https://api.projectchrono.org/wheeled_tire.html
