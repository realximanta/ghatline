# GHATLINE M6.1 — graphics and rendering overhaul

Base: `dev/ghatline` at `239835117ebb1e40dbd878069ad322d6e2bc4ffa` (M6 merged). The owner reported playing M6 on Windows. No frame-time result supplied. Active branch: `feat/m6.1-graphics-overhaul`; draft PR #8. No merge or publication.

## What changed
- Streamed cells use one shared, opaque material with a small mipmapped data tile for asphalt, gravel, meadow, rock, snow, stucco, timber and slate. Lane paint and other original surface colors retain a neutral treatment.
- Spruce silhouettes use a shared low-triangle crown; Alpine houses have pitched roofs, gables, balconies and shutters in the existing cell batch. Fixture tests cover both sides of the road. No extra gameplay colliders.
- Cloud cover, local fog and light remain coupled to the existing weather model and renderer. All assets are original and documented in `ASSETS.md`.
- Captures use the same camera transform, route, weather/time and 1280×720 size on both revisions. CI makes the before/after files and the Windows test build available separately.

## Verification and limits
- The exact M6 base passed the headless gameplay regressions. The integrated preview passed the M5 and M6 scene suites; the candidate must also pass the bundled CI at its own head.
- The ordered obstacle footprints match across all 66 streamed cells. No vehicle dynamics, input, collision radii, traffic, or weather physics were changed.
- Local headless checks are not visual screenshots, Windows startup, or a physical HD 4600 benchmark. Keep the 1280×720 target with 960×540 and 854×480 alternatives. Review hosted screenshots and Windows smoke before asking the owner to test.
- On the target PC, compare the same daytime route sections, drive through village/tunnel/bridge, try heavy weather, and note smoothness, settings and any FPS. Stop and wait for the owner's approval before M7 or any merge.

Production sequence after M6.1: ten further batches, one for each M7, M8, M9, M9.1, M10, M11, M11.1, M12, M13, M14. The owner requested GPT-6.2 Astra Ultra for every worker. Do not advance past M6.1, M9.1, or M11.1 without physical owner approval. Do not merge or publish without approval.
