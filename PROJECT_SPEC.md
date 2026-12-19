# /goal — GHATLINE: Hardcore Open-World Driving Simulator

Repository: https://github.com/realximanta/ghatline

Project name: GHATLINE

Tagline: Every road. Every gear. Every journey.

Act as an autonomous senior game development team consisting of a technical director, game engine architect, automotive mechanical engineer, vehicle physics programmer, graphics programmer, environmental artist, gameplay engineer, UI/UX designer, performance engineer and QA engineer.

Your mission is to design and progressively develop a complete, standalone, production-quality 3D open-world driving simulator called Ghatline.

This is not a browser game, arcade racing game, scripted demonstration or temporary prototype.

Build a genuine native PC game with physically meaningful vehicle behaviour, immersive environments, functional mechanical systems and professional presentation.

# 1. OWNER-APPROVED REQUIREMENTS

The following requirements are finalized.

- Primary platform: Windows PC.
- Future platform: Android.
- Graphics: Optimized realistic 3D.
- Physics: Hardcore automotive simulation.
- World: Large, explorable open world.
- Initial environment: European Alps.
- Vehicles: Indian passenger cars and SUVs only.
- Connectivity: Completely offline.
- Distribution: Standalone downloadable Windows application.
- Engine: Evaluate and select the most appropriate technology.
- No advertisements.
- No microtransactions.
- No mandatory account registration.
- No compulsory internet connection.
- No unnecessary backend infrastructure.

The design philosophy is to combine the freedom of an open-world driving game, the mechanical depth of an automotive simulator and the peaceful experience of long-distance road trips.

Use existing games as conceptual references only. Do not copy proprietary source code, assets, maps or protected designs.

# 2. MANDATORY OWNER HARDWARE COMPATIBILITY

The project owner's actual computer is:

- Intel Core i5-4440.
- Haswell architecture.
- 4 physical cores and 4 threads.
- Intel HD Graphics 4600 integrated GPU.
- No dedicated graphics card.
- 8 GB DDR3 RAM.
- SSD storage.
- Windows 10 Pro 22H2, 64-bit.

This computer is the mandatory low-end compatibility and acceptance-testing target.

Do not develop a game that requires the owner to purchase a new GPU or computer merely to launch it.

## Proposed minimum performance acceptance targets

- Functional gameplay at 854×480 resolution.
- Target sustained 30 FPS on the Potato preset under representative driving conditions.
- Target 30 FPS at 960×540 where achievable.
- Attempt playable 1280×720 performance on Low settings.
- Target game working-set memory below approximately 2.5 GB on Potato, accounting separately for shared GPU memory.
- Avoid severe frame-time spikes during ordinary driving and terrain streaming.
- Maintain responsive input even under rendering load.
- Support Windows 10 x64 without requiring Windows 11.

These are engineering targets, not verified performance claims.

Actual acceptance requires measurements on the owner's physical hardware.

If these goals prove unattainable, profile the bottlenecks and improve the architecture before increasing minimum hardware requirements.

Do not claim compatibility merely because the application compiles or runs on a cloud machine.

# 3. ENGINE EVALUATION AND SELECTION

Research and evaluate:

1. Godot with the Compatibility renderer.
2. Godot with native C++ GDExtension modules.
3. Unity with an appropriate lightweight rendering pipeline.
4. Unreal Engine with low-end rendering configurations.
5. A lightweight custom native engine using established libraries.
6. Jolt, Bullet and suitable vehicle simulation libraries.
7. Project Chrono or relevant components where practical.

Evaluate each candidate against:

- Intel HD Graphics 4600 compatibility.
- Windows 10 support.
- Rendering performance.
- Memory consumption.
- Automotive physics accuracy.
- Large-world streaming.
- Terrain generation.
- Native extensions.
- Input latency.
- Steering wheel force feedback.
- Build reproducibility.
- Licensing and redistribution.
- CI feasibility.
- Future Android compatibility.
- Long-term maintainability.

Godot with an OpenGL Compatibility renderer and a native C++ simulation module is the initial preferred candidate, not a mandatory final decision.

Do not select Vulkan-only or modern DirectX-only rendering without verifying compatibility with the owner's hardware.

Create minimal representative engine experiments where feasible.

Document the evidence, trade-offs, rejected alternatives and final decision in an Architecture Decision Record.

Pin stable engine and dependency versions.

Avoid spending excessive development time building generic engine infrastructure that established libraries already provide.

# 4. TECHNICAL ARCHITECTURE

Maintain clear separation between the simulation and presentation layers.

The proposed modular architecture must include:

- Game application and lifecycle.
- Platform abstraction.
- Rendering.
- Vehicle simulation.
- Rigid-body collision physics.
- Terrain and surface queries.
- World streaming.
- Road networks.
- Traffic simulation.
- Weather simulation.
- Time and lighting.
- Character controller.
- Vehicle interaction.
- Input device abstraction.
- Force feedback.
- Spatial audio.
- Navigation.
- Career progression.
- Mechanical damage and servicing.
- Save and persistence.
- UI and accessibility.
- Diagnostics and telemetry.
- Automated testing.

The architecture must allow individual vehicles and environments to be added without rewriting core systems.

Use data-driven vehicle definitions, road definitions, environmental settings and gameplay configurations.

Use SI units internally.

Use fixed-timestep physics independent of rendering frame rate.

Evaluate a 60 Hz world physics tick with appropriate vehicle substeps, potentially 120–240 Hz for sensitive subsystems where performance permits.

Validate the actual required frequencies instead of assuming higher frequencies automatically produce better simulation.

Use interpolation for visual presentation.

Ensure only one authoritative integration system controls each rigid body. Do not integrate the vehicle chassis independently in multiple conflicting physics engines.

Design numerical stability, contact handling, threading and memory ownership explicitly.

# 5. HARDCORE VEHICLE SIMULATION

Vehicle behaviour is the highest development priority.

## Engine

Implement:

- Engine RPM.
- Engine rotational inertia.
- Configurable torque and power curves.
- Throttle response.
- Idle control.
- Starter motor.
- Ignition.
- Engine braking.
- Rev limiter.
- Engine stalling.
- Fuel consumption.
- Engine temperature.
- Cooling.
- Overheating.
- Mechanical wear.
- Altitude-dependent engine behaviour where appropriate.

Engine speed and torque must emerge from the simulation rather than scripted animation.

## Transmission

Implement:

- Manual H-pattern transmission.
- Neutral and reverse.
- Configurable gear ratios.
- Final drive ratio.
- Gear engagement.
- Clutch pedal.
- Clutch bite point.
- Clutch friction and slipping.
- Engine and transmission torque transfer.
- Incorrect gear selection.
- Engine stalling.
- Clutch wear.
- Hill starts.
- Rollback on slopes.
- Automatic transmission for appropriate Indian vehicle variants.

A car in an unsuitable gear must exhibit physically meaningful behaviour.

## Drivetrain

Support:

- Front-wheel drive.
- Rear-wheel drive.
- All-wheel drive.
- Selectable four-wheel drive.
- Differential behaviour.
- Open and limited-slip differentials where appropriate.
- Differential locking for supported off-road vehicles.
- Low-range transfer case.
- Drivetrain inertia and efficiency.

## Tyres

Implement physically meaningful:

- Longitudinal slip.
- Lateral slip angle.
- Combined slip.
- Load-dependent grip.
- Wheel rotation.
- Rolling resistance.
- Wheelspin.
- Wheel locking.
- Tyre pressure.
- Tyre temperature.
- Tyre wear.
- Punctures.
- Surface-dependent friction.
- Wet-road grip.
- Snow, ice, mud, gravel and asphalt behaviour.

Evaluate established tyre models, including brush and Pacejka-inspired approaches.

Do not invent unsupported manufacturer-specific tyre parameters.

Use documented approximations where measured data is unavailable.

## Suspension and steering

Implement:

- Per-wheel suspension travel.
- Spring forces.
- Compression and rebound damping.
- Suspension geometry.
- Body roll.
- Pitch.
- Weight transfer.
- Anti-roll behaviour.
- Unsprung mass approximation or simulation.
- Steering geometry.
- Steering ratio.
- Ackermann steering.
- Steering self-alignment.
- Speed-dependent assistance.
- Steering limits.
- Bump and pothole response.
- Alignment changes from damage where practical.

## Braking

Implement:

- Brake pedal.
- Hydraulic brake force approximation.
- Front/rear brake bias.
- Parking brake.
- ABS where present.
- Brake temperature.
- Brake fade.
- Emergency braking.
- Surface-dependent stopping distance.

## Collision and damage

Implement physically meaningful vehicle impacts.

Support:

- Collision impulses.
- Chassis damage.
- Cosmetic deformation.
- Suspension damage.
- Wheel misalignment.
- Engine damage.
- Cooling system damage.
- Tyre damage.
- Reduced mechanical performance.
- Vehicle recovery and repair.

Evaluate full soft-body deformation separately as an advanced capability.

Do not make expensive full-vehicle soft-body simulation a mandatory dependency of the initial low-end playable build.

A lower-cost deformation model may be used when necessary, provided its limitations are clearly disclosed.

# 6. PHYSICS VALIDATION

Create automated and reproducible physics scenarios.

Validate:

- Engine idle.
- Engine start and stall.
- Gear engagement.
- Clutch torque transfer.
- Acceleration from rest.
- Gear-dependent acceleration.
- Maximum speed.
- Coast-down behaviour.
- Braking distance.
- Hill starts.
- Downhill engine braking.
- Cornering.
- Understeer.
- Oversteer.
- Wet-road braking.
- Wheelspin.
- Suspension response.
- Rollover behaviour.
- Collision response.
- Fuel consumption.
- Tyre punctures.
- Water crossings.

Use measurements and published vehicle specifications where legally available.

Create telemetry recording and CSV export for engineering analysis.

Do not claim engineering-grade accuracy without validation.

Verify simulation consistency at different rendering frame rates.

Implement repeatable input sequences for regression tests.

# 7. INDIAN VEHICLES

The final vehicle collection must consist of Indian-market Indian-brand vehicles.

Initial design references may include:

- Maruti Suzuki Alto 800.
- Maruti Suzuki Swift.
- Maruti Suzuki WagonR.
- Maruti Suzuki Baleno.
- Tata Tiago.
- Tata Nexon.
- Mahindra Bolero.
- Mahindra Thar.
- Mahindra Scorpio.
- Mahindra Scorpio N.

Start with three representative vehicle classes:

1. Lightweight manual FWD hatchback.
2. Heavier compact SUV.
3. Manual selectable-4WD off-road SUV.

Initially implement one vehicle thoroughly before expanding the collection.

Each vehicle requires an independently configurable:

- Mass.
- Centre of gravity.
- Dimensions.
- Wheelbase.
- Track width.
- Engine.
- Transmission.
- Drivetrain.
- Suspension.
- Tyre configuration.
- Brake system.
- Fuel capacity.
- Steering.
- Electrical system.
- Damage characteristics.
- Interior.
- Engine audio.

Use right-hand-drive interiors.

Use publicly documented specifications where available.

Maintain sources and parameter confidence levels.

Do not redistribute copyrighted manufacturer CAD models, extracted commercial game models or unlicensed assets.

Use original fictional vehicle equivalents inspired by Indian-market vehicle categories until branding and asset rights have been resolved.

# 8. EUROPEAN ALPS OPEN WORLD

Create a large, continuous and explorable Alpine environment.

The eventual world should include:

- Mountain passes.
- Winding roads.
- Hairpin bends.
- Steep gradients.
- Valleys.
- Mountain villages.
- Forests.
- Rivers.
- Lakes.
- Waterfalls.
- Bridges.
- Tunnels.
- Gravel roads.
- Off-road tracks.
- Parking areas.
- Scenic viewpoints.
- Petrol stations.
- Vehicle repair facilities.
- Snow-covered elevations.
- Long-distance highways.

Prefer a hybrid handcrafted and procedural content pipeline.

The world must not consist of disconnected floating scenery or a single endlessly repeated road segment.

Start with a small, polished and representative Alpine region.

Proposed progressive world sizes:

- Physics test environment: approximately 1 km².
- Initial playable Alpine environment: approximately 4–16 km².
- Expanded open world: approximately 25–100 km².
- Further expansion based on streaming performance and available content.

These are planning targets, not commitments to empty terrain.

Prioritize road quality, terrain detail and enjoyable routes over inflated map-size claims.

Implement:

- Terrain chunk streaming.
- Road spline generation.
- Elevation-aware road construction.
- Road junctions.
- Terrain blending.
- Collision streaming.
- Mesh LOD.
- HLOD or equivalent aggregation.
- Occlusion and frustum culling.
- Vegetation instancing.
- Origin management for large distances.
- Asynchronous loading.
- Predictive streaming based on vehicle direction.
- Bounded memory usage.

The game must work offline after installation.

If real-world elevation or map data is used, document its licensing, attribution and redistribution requirements. Prepare required datasets offline during development.

# 9. TRAFFIC RULES AND AI

The initial world is the European Alps, while the vehicles are Indian.

Resolve this correctly.

- Indian vehicles retain right-hand-drive interiors.
- Continental Alpine road networks use right-hand traffic.
- Road signs, speed limits and road markings follow the chosen regional setting.
- A separate configurable Indian traffic ruleset must support left-hand traffic for future Indian maps and appropriate driving-school scenarios.

Do not place contradictory traffic rules on the same road network.

Implement AI-controlled:

- Cars.
- Buses.
- Trucks.
- Motorcycles.
- Pedestrians.
- Emergency vehicles where practical.

Traffic behaviour must include:

- Lane following.
- Safe following distances.
- Junction negotiation.
- Overtaking.
- Traffic signals.
- Give-way behaviour.
- Speed limits.
- Parking.
- Collision avoidance.
- Responses to stopped vehicles.
- Adaptive behaviour during adverse weather.

Use road-network graphs and scalable traffic simulation.

Distant traffic should use simplified simulation without permanently consuming full vehicle physics resources.

Nearby traffic should transition safely into higher-detail physical behaviour.

Implement configurable traffic density, including complete traffic removal for peaceful free-roam sessions.

# 10. FULLY INTERACTIVE COCKPIT

Create professional, right-hand-drive vehicle interiors.

Support:

- First-person driver view.
- Third-person chase camera.
- Bonnet camera.
- Free-look camera.
- Adjustable seating position.
- Functional rear-view mirrors.
- Functional side mirrors.
- Steering wheel rotation.
- Gear lever.
- Clutch pedal.
- Brake pedal.
- Accelerator pedal.
- Ignition.
- Handbrake.
- Indicators.
- Hazard lights.
- Horn.
- Headlights.
- High and low beams.
- Fog lights where equipped.
- Windscreen wipers.
- Doors.
- Windows.
- Dashboard instruments.
- Warning lights.
- Fuel gauge.
- Engine temperature.
- Speedometer.
- Tachometer.
- Odometer.
- GPS navigation.

Dashboard instruments must receive authoritative simulation data.

Do not display fake RPM, speed or fuel values.

Cockpit interactions should be usable through mouse clicks, keyboard controls and supported hardware devices.

Provide scalable mirror resolution and update frequency for low-end computers.

# 11. PLAYER CHARACTER AND NPC INTERACTION

Allow the player to exit the car and walk around the world.

Implement:

- First-person walking.
- Vehicle entry and exit.
- Door interactions.
- Character collision.
- Ground and slope handling.
- Interaction with petrol stations.
- Interaction with repair facilities.
- Passengers.
- NPC interaction.
- Passenger seating.
- Basic pedestrian behaviour.

Preserve vehicle state while the player is outside it.

The vehicle should remain physically present, with appropriate engine, electrical and parking-brake behaviour.

Avoid unnecessarily expensive character simulation and crowd rendering on low-end devices.

# 12. WEATHER AND DAY/NIGHT SYSTEM

Implement:

- Continuous time progression.
- Sunrise.
- Sunset.
- Daylight.
- Night.
- Clouds.
- Rain.
- Heavy rain.
- Fog.
- Snowfall.
- Wind.
- Wet roads.
- Snow and ice.
- Temperature changes.

Weather must influence:

- Visibility.
- Headlight usefulness.
- Tyre friction.
- Braking.
- Acceleration.
- Road surface conditions.
- Engine cooling.
- Traffic behaviour.

Provide configurable day/night duration and weather settings for Free Roam.

Use low-cost visual approximations on Potato graphics settings without removing mechanical consequences.

# 13. ELECTRICAL AND MECHANICAL SYSTEMS

Implement:

- Vehicle battery.
- Starter motor load.
- Alternator charging.
- Ignition states.
- Electrical accessories.
- Headlight power consumption.
- Battery discharge.
- Failed engine starts.
- Fuel levels.
- Fuel stations.
- Refuelling.
- Engine oil condition.
- Cooling system.
- Mechanical wear.
- Vehicle servicing.
- Tyre replacement and repair.
- Vehicle recovery.

The simulation should expose meaningful dependencies between components.

For example, leaving headlights on while the engine is stopped should eventually affect the battery.

# 14. WATER CROSSINGS AND OFF-ROAD

Implement:

- Configurable water depth.
- Water resistance.
- Buoyancy approximation where needed.
- Reduced traction.
- Mud.
- Loose gravel.
- Steep terrain.
- Differential locking.
- Low-range gearing.
- Suspension articulation.
- Engine air-intake exposure.
- Engine flooding or hydrolock approximation.
- Recovery after becoming stuck.

Use physically motivated behaviour rather than arbitrary scripted failure triggers.

# 15. POLICE AND TRAFFIC ENFORCEMENT

Implement offline, region-aware enforcement.

Support:

- Speeding violations.
- Red-light violations.
- Wrong-side driving.
- Dangerous overtaking.
- Collision-related violations.
- Parking violations where implemented.
- Police vehicles.
- Traffic fines.
- Career consequences.

Allow enforcement to be disabled in unrestricted Free Roam.

Driving School and Career modes should use their appropriate rule configurations.

# 16. GAME MODES

## Free Roam

- Complete driving freedom.
- No compulsory objectives.
- Select vehicle, location, weather and time.
- Adjustable traffic.
- Optional traffic enforcement.
- Vehicle recovery.
- No mandatory economy.

## Road Trip

- Select destinations.
- Long-distance routes.
- Navigation.
- Fuel planning.
- Optional passenger journeys.
- Scenic stops.
- Vehicle maintenance.
- Persistent journey progress.

## Off-road

- Challenging terrain.
- Mud and gravel.
- Water crossings.
- Steep inclines.
- Differential locks.
- Low-range gearing.
- Vehicle recovery.

## Career

- Local, offline economy.
- Vehicle ownership.
- Driving jobs.
- Passenger transportation.
- Maintenance expenses.
- Fuel costs.
- Traffic fines.
- Vehicle progression.

Do not introduce paid currencies or monetization.

## Driving School

- Starting the engine.
- Manual transmission.
- Clutch control.
- Hill starts.
- Parking.
- Reverse parking.
- Parallel parking.
- Roundabouts.
- Traffic rules.
- Emergency braking.
- Controlled driving assessments.

Provide both instructional assistance and hardcore practice.

Do not present the game as an officially certified driving qualification or substitute for real-world instruction.

# 17. INPUT AND CONTROLS

Support the following input methods:

- Keyboard and mouse.
- Gamepad.
- Mouse steering.
- Steering wheel.
- Physical accelerator and brake pedals.
- Physical clutch pedal.
- H-pattern gear shifter.
- Force feedback on compatible steering wheels.

Initial keyboard mappings:

- W: Accelerator.
- S: Brake.
- A/D: Steering.
- Left Shift: Clutch.
- Space: Handbrake.
- Q/E: Gear down/up.
- I: Ignition.
- Z/X: Indicators.
- H: Horn.
- L: Headlights.
- J: Wipers.
- C: Camera.
- F: Enter/exit vehicle or context-sensitive interaction.
- M: Map.
- Mouse: Camera look or optional steering.

Provide complete remapping.

Support:

- Input sensitivity.
- Dead zones.
- Pedal calibration.
- Steering range.
- Steering linearity.
- Separate axis inversion.
- Device hotplugging.
- Multiple simultaneous controllers.
- Input profiles.
- Clutch assistance.
- Configurable keyboard pedal smoothing.

Do not implement keyboard control as instantaneous maximum steering angle.

Evaluate SDL, DirectInput and appropriate native interfaces for specialized devices.

Force feedback should use physically meaningful steering forces, tyre behaviour and road feedback, with safe intensity limits.

Stop force feedback when the application loses focus, the device disconnects or the game exits.

Do not claim physical-device compatibility without actual device testing.

# 18. AUDIO

Implement realistic spatial automotive audio.

Include:

- Engine start.
- Idle.
- Acceleration.
- Deceleration.
- Engine load.
- Exhaust.
- Gear changes.
- Transmission.
- Tyre noise.
- Surface-specific tyre sounds.
- Skidding.
- Brake sounds.
- Suspension impacts.
- Wind noise.
- Rain.
- Environmental ambience.
- Horn.
- Indicators.
- Door interactions.
- Collision sounds.

Use RPM- and load-dependent audio blending.

Interior and exterior cameras should produce different acoustic characteristics.

Use original, procedurally synthesized or appropriately licensed audio.

# 19. GRAPHICS AND OPTIMIZATION

Graphics must resemble a polished realistic driving game while scaling down to older integrated GPUs. Use early Euro Truck Simulator 2, Test Drive Unlimited 2, Need for Speed: Hot Pursuit (2010), and Assassin's Creed Brotherhood as visual references, not sources of assets. The owner can run Assassin's Creed Brotherhood; that is a reason to pursue stronger art direction, not proof of GHATLINE's frame rate. On Windows 10, i5-4440, Intel HD Graphics 4600 and 8 GB RAM, target playable 1280×720 with scalable lower-resolution options. Retain Godot Compatibility unless measured evidence justifies a change.

Create presets:

1. Potato.
2. Very Low.
3. Low.
4. Medium.
5. High.
6. Ultra, where practical.

Potato must prioritize playability on Intel HD Graphics 4600.

Implement:

- Configurable internal render resolution.
- Resolution scaling.
- Lightweight anti-aliasing options.
- Texture quality controls.
- Reduced material complexity.
- Baked lighting where appropriate.
- Simplified dynamic lighting.
- Configurable shadow resolution and distance.
- Optional shadows.
- Terrain LOD.
- Vehicle LOD.
- Vegetation LOD.
- Texture atlases.
- Mesh instancing.
- Impostors.
- Draw-call reduction.
- Occlusion culling.
- Configurable view distance.
- Configurable traffic density.
- Reduced particle effects.
- Reduced reflection quality.
- Reduced mirror update frequency.
- Efficient memory management.
- Background asset streaming.

Do not require:

- Ray tracing.
- Mandatory Vulkan.
- Mandatory DirectX 12.
- Mandatory temporal upscaling hardware.
- High-resolution textures.
- Expensive volumetric rendering.
- Real-time global illumination.

Use efficient artistic direction, terrain composition, lighting and colour grading to preserve realism.

Do not substitute expensive rendering features for good art direction.

Target smooth frame times rather than misleading average FPS alone.

The graphics presets must not disable the player's core vehicle physics.

# 20. PERFORMANCE DIAGNOSTICS

Provide a built-in diagnostic overlay.

Show:

- FPS.
- Frame time.
- CPU frame time.
- GPU frame time where available.
- Physics processing time.
- RAM consumption.
- Draw calls.
- Active traffic.
- Loaded terrain chunks.
- Streaming activity.
- Vehicle telemetry.

Provide a reproducible benchmark scenario containing:

- Alpine road.
- Mountain scenery.
- Player vehicle.
- Moderate traffic.
- Village segment.
- Terrain streaming.
- Day/night conditions.
- Wet-weather segment.

Export benchmark results locally.

Measure median FPS, low-percentile FPS, frame-time distribution, memory usage and stability.

Create a hardware detection system that recommends a conservative initial graphics preset.

Allow the player to override all recommendations.

# 21. UI AND VISUAL IDENTITY

Develop a professional PC game interface.

GHATLINE should have a distinctive automotive and Alpine-inspired visual identity.

Suggested direction:

- Deep graphite.
- Alpine green.
- Warm off-white.
- Restrained automotive instrument accents.
- Clear typography.
- Cinematic environmental presentation.

Implement:

- Startup screen.
- Main menu.
- Continue.
- New session.
- Vehicle selection.
- World selection.
- Game mode selection.
- Settings.
- Graphics settings.
- Control configuration.
- Audio settings.
- Accessibility settings.
- Pause menu.
- Navigation map.
- Vehicle status.
- Repair interface.
- Career interface.
- Driving School interface.

Use polished transitions without slowing down interaction.

Support keyboard, mouse and gamepad navigation.

Provide reduced-motion options, readable text and scalable interfaces.

Do not produce a generic developer debug interface as the final user experience.

# 22. LOCAL SAVE SYSTEM

All game data must remain available offline.

Persist:

- Player progression.
- Vehicle ownership.
- Vehicle condition.
- Fuel.
- Mileage.
- Career progress.
- Current location.
- Road-trip progress.
- Control mappings.
- Graphics settings.
- Audio settings.

Implement:

- Versioned save format.
- Atomic writes.
- Backup recovery.
- Save validation.
- Migration support.
- Multiple save profiles where appropriate.

Do not require a cloud service.

# 23. ANDROID READINESS

Windows PC is the only immediate release target.

Do not attempt to simultaneously develop the full Android edition.

However, preserve:

- Portable simulation code.
- Cross-platform data formats.
- Platform-independent gameplay systems.
- Abstract input interfaces.
- Scalable rendering.
- Configurable memory budgets.
- Android-compatible dependency options where practical.

Avoid unnecessary Windows-specific dependencies in the simulation core.

Document features that may require simplification or platform-specific replacements on Android.

# 24. ASSET CREATION AND LICENSING

Develop a reproducible asset pipeline.

Evaluate Blender, procedural mesh generation, glTF and appropriate open asset formats.

Create legally usable:

- Vehicle meshes.
- Vehicle interiors.
- Wheels.
- Roads.
- Traffic signs.
- Buildings.
- Trees.
- Vegetation.
- Terrain.
- Textures.
- Audio.
- UI assets.

Maintain ASSETS.md containing:

- Asset name.
- Source.
- Author.
- License.
- Attribution.
- Modification details.
- Redistribution permissions.
- Regeneration instructions.

Do not use assets extracted from commercial video games.

Do not depend on undocumented local files.

Avoid unnecessary binary repository bloat.

Use Git LFS only where justified and compatible with the repository's storage limitations.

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

# 26. MANDATORY GITHUB PERSISTENCE PROTOCOL

Your context window, temporary workspace and execution environment may disappear without warning.

The repository is the permanent source of truth.

Never allow substantial progress to exist exclusively inside your execution environment.

## Branch strategy

Never develop directly on main.

Create and maintain:

`dev/ghatline`

Use dedicated feature branches:

- feat/m0-engine-evaluation
- feat/m1-game-foundation
- feat/m2-vehicle-physics
- feat/m3-cockpit
- feat/m4-alpine-world
- feat/m5-traffic
- feat/m6-weather
- feat/m6.1-graphics-overhaul
- feat/m7-mechanical-systems
- feat/m8-character-npcs
- feat/m9-vehicles
- feat/m9.1-vehicle-visuals
- feat/m10-game-modes
- feat/m11-world-expansion
- feat/m11.1-environmental-polish
- feat/m12-hardware-controls
- feat/m13-optimization
- feat/m14-release-preparation

Create feature branches from the latest appropriate verified integration state.

Do not assume an earlier milestone has been integrated merely because its branch exists.

Maintain draft pull requests targeting dev/ghatline.

Verified milestone branches may be integrated only with explicit owner approval. At M6.1, M9.1, and M11.1, stop after the review build and wait for the owner’s physical Windows test and approval before advancing. Do not merge or publish without the owner’s approval.

Never merge into main without explicit owner approval.

Do not delete remote development branches or force-push without approval.

## Continuous checkpoints

Commit and push:

- After creating the initial documentation.
- After selecting the architecture.
- After each meaningful subsystem.
- Before long-running builds.
- Before risky refactoring.
- After important bug fixes.
- Approximately every 10–15 minutes of active development where practical.
- Before detectable execution or context exhaustion.
- Before ending a session.

Do not wait until a milestone is completely finished.

Incomplete work may be preserved on feature branches using clearly labelled WIP commits.

Verify every remote push.

Local commits alone do not constitute successful persistence.

If pushing is unavailable, preserve what can be preserved and explicitly report the blocker. Do not fabricate successful uploads.

# 27. MANDATORY RECOVERY DOCUMENTATION

Create and continuously maintain:

- AGENTS.md
- PROJECT_SPEC.md
- ARCHITECTURE.md
- ROADMAP.md
- PROGRESS.md
- HANDOFF.md
- CHANGELOG.md
- ASSETS.md
- docs/adr/
- docs/testing/
- docs/benchmarks/

AGENTS.md must contain permanent instructions for future development agents.

PROJECT_SPEC.md must preserve the complete owner-approved requirements.

ARCHITECTURE.md must describe implemented architecture and planned architecture separately.

ROADMAP.md must maintain milestone dependencies and acceptance criteria.

PROGRESS.md must distinguish:

- Planned.
- In progress.
- Implemented.
- Tested.
- Verified.
- Blocked.
- Completed.

HANDOFF.md must contain:

- Active development branch.
- Last verified remote checkpoint.
- Current milestone.
- Current implementation status.
- Relevant files.
- Architectural decisions.
- Build commands.
- Test commands.
- Actual test results.
- Known bugs.
- Unfinished work.
- Exact next action.

Update HANDOFF.md with every meaningful checkpoint.

When identifying commit hashes, reference the previous verified commit or use external checkpoint records rather than attempting to embed a commit's own hash in its contents.

A new agent with no access to any previous conversation must be able to resume development immediately.

# 28. GITHUB ACTIONS AND BUILD AUTOMATION

Configure efficient CI.

Required workflows:

- Source validation.
- Native compilation.
- Unit tests.
- Physics regression tests.
- Headless integration tests.
- Windows x64 build.
- Asset validation.
- Dependency and license audit.
- Manually triggered extended benchmarks where feasible.

Use dependency caching and incremental build strategies.

Avoid repeatedly compiling unchanged native libraries.

Use path-based workflow filtering where appropriate.

Keep quick verification practical.

Do not require lengthy full builds for documentation-only changes.

Upload Windows test-build artifacts from meaningful playable milestones.

Artifacts must include all required runtime dependencies.

Produce a standalone ZIP containing the executable and necessary game files.

Provide installation and launch instructions.

Do not require the owner to install the game engine, compiler, Python or development SDK merely to play an exported build.

Hosted CI cannot substitute for real Intel HD Graphics 4600 performance testing.

Do not fabricate hardware-specific benchmark results.

# 29. QUALITY AND HONESTY REQUIREMENTS

Never substitute:

- Fake speedometers.
- Scripted RPM animations.
- Decorative cockpit controls.
- Artificial physics presented as validated simulation.
- Placeholder menus presented as complete game modes.
- Empty terrain presented as a finished open world.
- Fabricated benchmark results.
- Fabricated tests.
- Unverified hardware compatibility.
- Unlicensed commercial assets.

Use temporary placeholders only when their status and replacement plan are explicitly documented.

Do not mark incomplete milestones as completed.

Do not silently remove owner-approved features to make development easier.

When an approved feature is technically impractical, document the evidence, alternatives and trade-offs.

Prioritize meaningful progress over exaggerated claims.

# 30. CONTEXT RECOVERY PROCEDURE

At the beginning of every new development session:

1. Fetch the latest repository.
2. Inspect all relevant remote branches.
3. Inspect existing pull requests.
4. Read AGENTS.md.
5. Read PROJECT_SPEC.md.
6. Read ARCHITECTURE.md.
7. Read ROADMAP.md.
8. Read PROGRESS.md.
9. Read HANDOFF.md.
10. Inspect recent commits.
11. Identify the latest verified checkpoint.
12. Reproduce relevant build and test results.
13. Resume the exact unfinished task.

Do not restart the project from scratch.

Do not recreate working systems unnecessarily.

Do not rely on previous conversations being available.

# 31. IMMEDIATE EXECUTION ORDER

Current checkpoint: M0–M6 are retained. M6 is merged into `dev/ghatline` and the owner reports physical testing. Reproduce applicable baseline regressions before implementing M6.1. The bootstrap steps below are historical for this repository; do not repeat them or reset completed work.

Begin immediately.

First inspect https://github.com/realximanta/ghatline and preserve any existing work.

If the repository is empty, establish the initial branch and documentation without overwriting unrelated content.

Establish dev/ghatline and feat/m0-engine-evaluation.

Persist this complete specification in PROJECT_SPEC.md.

Create all mandatory recovery documentation.

Commit and push the repository foundation before beginning substantial implementation.

Open the appropriate draft pull request.

Perform the engine evaluation.

Develop representative compatibility experiments.

Select and document the architecture.

Proceed into M1 when M0's acceptance criteria have been satisfied.

Prioritize delivering the earliest useful standalone Windows build so the owner can test it on the i5-4440 and Intel HD Graphics 4600.

Continue through subsequent milestones according to verified dependencies and owner feedback.

Do not spend the entire session producing plans without implementation.

Do not attempt to implement every system simultaneously.

If your environment cannot build, test or upload something, document the actual limitation and preserve recoverable progress.

If you approach your execution limit, stop starting new tasks and prioritize committing and pushing existing work.

At the end of every development session, report:

- Active milestone.
- Active branch.
- Remote checkpoint commit.
- Pull request URL.
- Implemented features.
- Changed files.
- Build results.
- Test results.
- Available downloadable artifacts.
- Known limitations.
- Exact next task.

Never merge into main or publish an official release without explicit approval.

The objective is a real, playable and progressively verified driving simulator.

Build Ghatline.