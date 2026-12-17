# 25. DEVELOPMENT ROADMAP

Develop sequentially through verified milestones.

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
