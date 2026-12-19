# GHATLINE M7 — mechanical systems and optional off-road ford

- Based on `dev/ghatline` after owner-tested, approved and merged M6.1 (94d5e91).
- Active branch `feat/m7-mechanical-systems`. Existing fuel, weather, keyboard, and menu remain. No merge or release.
- Added battery and alternator, starter draw, coolant and wear, per-wheel pressure and damage, collision punctures, station repairs, optional shallow/deep gravel ford, flooding/drying and a toggleable FWD throttle assist. Healthy grip/torque remains unchanged.
- Local Godot 4.8: powertrain 20/20, tyres 19/19, off-road 28/28, M7 integrated scene 10/10 and existing M5/M6 scene checks passed. Windows packaged startup remains a separate hosted check.
- Owner test: before starting, inspect the new mechanical readout; start with I; try the optional ford around Val Sera station 3060 m; operate service at a station with the engine off by holding Y for two seconds; F still refuels. T toggles FWD traction assist, not 4WD. No physical Windows performance claim.
- M7 and M8 develop in parallel with three GPT-6.2 Astra Ultra workers per milestone. Integrate and test M7 first. M8 is a separate stacked candidate, never a merge. Do not advance work past the next required graphics approval.
