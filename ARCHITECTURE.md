# Architecture
Implemented so far at bootstrap: repository records only.
Planned: isolate fixed-step SI simulation from interpolated presentation, data, platform and test adapters. See PROJECT_SPEC.md §4 for complete boundaries.

Decision 001 selects Godot Compatibility. Planned M0 flow is keyboard → 60 Hz planar integrator → interpolated vehicle transform → chase camera. Static scenery shares geometry by material. Simulation owns numeric state on the main thread. M2 replaces the planar integrator when rigid-body contacts arrive. Compare fixed-step convergence before introducing substeps.
Implemented M0: game/pass.gd batches static road and trees by material, attaches camera to the interpolated body and updates diagnostics per frame. game/motion.gd owns motion.

M1 game/menu.gd owns display choices. The pass scene gates fixed physics on session state and keeps the HUD separate from menu controls. Camera changes share a single simulated car. No save or settings persistence yet.

M2 decision: keep one custom integrator for the road test. Horizontal motion, yaw, sprung heave, pitch and roll use SI forces at four contact patches. Forward and left are positive. Car parameters in kaveri.gd are hypothetical. Engine speed integrates net torque, governor and drag. An impulse-limited friction clutch drives the average front axle through an ideal open differential. Per-wheel spin is integrated separately. Use a linear slip response capped by a friction circle, a simple approximation to the elastic and sliding regions of a brush model. No measured coefficients for a Pacejka fit. Linear spring preload, separate rebound damping and anti-roll coupling assume continuous road contact. No unsprung masses, obstacle impulses or rollover. Do not run a second rigid-body solver in parallel.

M3: pass.gd maps physical keys and controller axes/buttons into the 60 Hz loop. equipment.gd handles switches, starter pulse, lamps, driver window and door state, audio and independent camera textures. cluster.gd draws the RHD instruments from solver values and dispatches mouse clicks through the same switches. Three rear cameras share the 3D world. Economy refreshes one view per two rendered frames and high one per frame after initialization. Off disables all mirror renders. The odometer tracks session travel only. Engine tone is a synthesized loop pitched by crank speed.
