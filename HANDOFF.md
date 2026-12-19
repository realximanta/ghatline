# GHATLINE M11.1 — environmental realism and cinematic polish

- Branch `feat/m11.1-environment-polish`, based on the owner-merged and physically tested M11 commit `29560aa855f8f409226aef20ee4da3d701e5cd81` on `feat/m10-game-modes`.
- Focus: mountain silhouettes, treelines, water, village detailing and local atmosphere across Val Sera, Lago Bruma and Col Vetro. Reuse the existing Godot Compatibility rendering and stream budgets. Keep routes, controls, car physics, weather state and collision proxies intact.
- CI must run gameplay/streaming regressions and capture matched 1280×720 scenery and weather frames from M11 and this candidate. Software Mesa results are not HD 4600 performance measurements.
- No merge or published release. Tuku requested three GPT-6.2 Astra Ultra workers for this milestone, and another three for M12 **only after** M11.1 is tested and explicitly approved.
- Local Godot 4.8 evidence: 56/56 streaming checks over 180 boundaries, 29/29 landscape checks, 85/85 lighting checks, and all six screenshot setups validated. Collision and road geometry signatures match M11 for all three regions. Measured peak eight-cell geometry proxy versus M11: +0.44% Val Sera, +0.38% Lago Bruma and −0.75% Col Vetro. That proxy does not measure game RAM, GPU memory, or FPS.
