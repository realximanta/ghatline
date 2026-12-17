# Architecture
Implemented so far at bootstrap: repository records only.
Planned: isolate fixed-step SI simulation from interpolated presentation, data, platform and test adapters. See PROJECT_SPEC.md §4 for complete boundaries.

Decision 001 selects Godot Compatibility. Planned M0 flow is keyboard → 60 Hz planar integrator → interpolated vehicle transform → chase camera. Static scenery shares geometry by material. Simulation owns numeric state on the main thread. M2 replaces the planar integrator when rigid-body contacts arrive. Compare fixed-step convergence before introducing substeps.
Implemented M0: game/pass.gd batches static road and trees by material, attaches camera to the interpolated body and updates diagnostics per frame. game/motion.gd owns motion.

M1 game/menu.gd owns display choices. The pass scene gates fixed physics on session state and keeps the HUD separate from menu controls. Camera changes share a single simulated car. No save or settings persistence yet.
