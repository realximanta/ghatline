# 25. DEVELOPMENT ROADMAP

Develop sequentially through verified milestones. M6.1, M9.1, and M11.1 are added checkpoints; existing milestones keep their numbers and completed status. Use separate branches and draft PRs. Do not merge or publish without owner approval.

## M0 — Repository foundation and engine evaluation

- Inspect existing repository.
- Establish persistent development protocol.
- Create project documentation.
- Evaluate engines.
- Evaluate hardware compatibility.
- Produce initial rendering and physics experiments.
- Select engine and architecture.
- Configure reproducible Windows builds.

Acceptance: Documented engine decision, remote checkpoints, reproducible build and a runnable compatibility experiment.

## M1 — First playable native game

- Native Windows application.
- Basic professional menu.
- Graphics settings.
- Basic 3D test environment.
- One driveable Indian-inspired hatchback.
- Keyboard controls.
- Chase and cockpit cameras.
- Diagnostic overlay.
- Downloadable Windows test build through CI.

Acceptance: The owner can launch and drive the first vehicle on the physical target PC.

Basic vehicle behaviour may be provisional, but must be explicitly labelled as such.

## M2 — Core automotive physics

- Engine.
- Torque transfer.
- Transmission.
- Clutch.
- Tyres.
- Suspension.
- Steering.
- Braking.
- Weight transfer.
- Physics validation scenarios.

Acceptance: One vehicle demonstrates repeatable and physically meaningful driving behaviour.

## M3 — Complete vehicle controls and cockpit

- Interactive cockpit.
- Real instruments.
- Ignition.
- Lights.
- Indicators.
- Wipers.
- Mirrors.
- Vehicle audio.
- Gamepad and advanced input mappings.

Acceptance: The player can operate the vehicle from ignition to shutdown.

## M4 — Alpine open-world vertical slice

- Terrain streaming.
- Mountain roads.
- Villages.
- Forests.
- Tunnels.
- Bridges.
- Fuel station.
- Initial navigation.
- Low-end world-rendering optimization.

Acceptance: A continuous, polished Alpine route with functional driving and acceptable measured performance.

## M5 — Traffic and regional rules

- AI vehicles.
- Junctions.
- Road signs.
- Speed limits.
- Regional driving rules.
- Traffic density.
- Basic enforcement.

Acceptance: Reliable driving through representative traffic without severe simulation or performance problems.

## M6 — Weather, time and environmental physics

- Day/night cycle.
- Rain.
- Fog.
- Snow.
- Road grip changes.
- Visibility changes.
- Environmental audio.

Acceptance: Weather and time produce both visible and measurable mechanical consequences.

## M6.1 — Graphics and rendering overhaul

- Replace primitive scenery and flat materials with textured terrain and roads, more convincing vegetation and buildings, layered mountains, and atmospheric light.
- Establish a reusable asset pipeline for licensed textures and properly modelled low-cost meshes. Record each source and license; use original assets where practical.
- Preserve M0–M6 gameplay, physics, terrain collision, traffic, weather, controls, and test coverage. Keep Godot Compatibility unless measured evidence justifies a change.
- Target playable 1280×720 on Windows 10, i5-4440, Intel HD Graphics 4600, and 8 GB RAM with scalable lower resolutions.

Acceptance: Compare matching views before and after, run the M0–M6 regressions, deliver a downloadable Windows test build, and obtain physical owner approval before starting M7.

## M7 — Advanced mechanical systems and off-road

- Fuel.
- Battery.
- Alternator.
- Temperature.
- Wear.
- Damage.
- Punctures.
- Repair.
- Water crossings.
- Engine flooding.
- Off-road drivetrain systems.

Acceptance: Documented mechanical interactions and regression-tested failure scenarios.

## M8 — Character, passengers and NPCs

- Exit and enter vehicle.
- Walk around.
- Interact with facilities.
- Passenger system.
- NPC interaction.

Acceptance: Complete vehicle-to-character interaction loop with persistent vehicle state.

## M9 — Vehicle collection

- Additional hatchbacks.
- Compact SUVs.
- Off-road SUVs.
- Independent mechanical configurations.
- Distinct interiors and audio.

Acceptance: Multiple Indian-inspired vehicle classes exhibit demonstrably different handling.

## M9.1 — Automotive visual realism

- Refine vehicle silhouettes, curved bodywork, wheels, glass, paint, dashboards, interiors, and cockpit details after M9 adds the vehicle collection.
- Preserve verified dimensions, physics, cameras, and interactive controls.

Acceptance: Matched screenshots and regression tests show the visual changes and preserved controls; the owner tests the Windows build and approves before M10.

## M10 — Game modes

- Free Roam.
- Road Trip.
- Off-road.
- Career.
- Driving School.
- Persistent progression.
- Local economy.
- Police and fines.

Acceptance: All approved modes provide functional gameplay rather than placeholder menus.

## M11 — Expanded open world

- Additional Alpine regions.
- Improved world streaming.
- More roads.
- More facilities.
- Improved navigation.
- Environmental diversity.

Acceptance: Meaningful world expansion without exceeding established memory and performance budgets.

## M11.1 — Environmental realism and cinematic polish

- Refine the expanded Alpine world after M11: distant mountains, forests, villages, water, weather visuals, lighting, and regional variety.
- Preserve world-streaming and low-end performance budgets.

Acceptance: Test representative regions, routes and weather, publish before/after evidence to the draft PR and provide a Windows build; the owner physically tests and approves before M12.

## M12 — Advanced hardware controls

- Steering wheel.
- Physical pedals.
- H-pattern shifter.
- Force feedback.
- Calibration.
- Hardware compatibility testing.

Acceptance: Verified device support with clearly documented limitations.

## M13 — Production optimization and QA

- CPU profiling.
- GPU profiling.
- Memory optimization.
- Stability testing.
- Long-distance streaming tests.
- Save recovery tests.
- Accessibility.
- Hardware compatibility.
- Regression testing.

Acceptance: Successful physical-owner hardware tests or explicitly documented unresolved performance blockers.

## M14 — Windows release preparation

- Standalone Windows distribution.
- Clean installation testing.
- Packaging.
- Dependency audit.
- License audit.
- Documentation.
- Release notes.
- Final QA.
- Owner approval.

Do not publish an official release without owner authorization.

Each milestone depends on acceptance of its predecessor. Check the integrated revision before branching.

### Owner-directed delivery for M12–M14

Develop in parallel, then integrate against each predecessor. Deliver three separate
draft PRs and matching Windows candidates after their automated checks pass. The
owner will test M12, M13 and M14 individually after the batch is built, report
anything broken and decide when to merge. This changes the order of the physical
tests, not the requirement to run them or to obtain separate release approval.
