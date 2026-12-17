# Architecture
Implemented so far at bootstrap: repository records only.
Planned: isolate fixed-step SI simulation from interpolated presentation, data, platform and test adapters. See PROJECT_SPEC.md §4 for complete boundaries.

Decision 001 selects Godot Compatibility. Planned M0 flow is keyboard → 60 Hz planar integrator → interpolated vehicle transform → chase camera. Static scenery shares geometry by material. Simulation owns numeric state on the main thread. M2 replaces the planar integrator when rigid-body contacts arrive. Compare fixed-step convergence before introducing substeps.
