# GHATLINE M6.1 — graphics and rendering overhaul

- Base `dev/ghatline` at `239835117ebb1e40dbd878069ad322d6e2bc4ffa`. M6 weather is merged through PR #7 and the owner reports testing it. No measured hardware FPS has been provided.
- Branch `feat/m6.1-graphics-overhaul`; current checkpoint records the revised roadmap. M0–M6 stay intact; M6.1 is next, M9.1 follows M9 and M11.1 follows M11. No milestone has been renumbered or restarted.
- Re-run existing M0–M6 regression checks and capture baseline Val Sera views before modifying assets. Use Godot Compatibility and keep rendering presentation separate from physics, route geometry, traffic, and controls.
- First implementation: build a small reusable terrain/road material and scenery asset pipeline; record provenance and compare the same cameras, weather, time and resolution. Keep scalable low settings and target playable 1280×720 on Windows 10 / i5-4440 / HD 4600 / 8 GB.
- Delivery gates: verified regression results, before/after screenshots, downloadable Windows build and owner’s physical review. No advancement, merge, tag, or publication without approval.
