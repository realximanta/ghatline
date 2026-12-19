# M13 — save recovery, comfort settings and an extended drive

### What changes on the PC

**Start or pause → Accessibility…** opens two optional controls. **Steady chase camera** takes suspension pitch, roll and heave out of the external camera mount. Road grade, steering, the visible car, cockpit/bonnet cameras, manual look and the physics solver still work normally. **Larger road and on-foot text** enlarges speed limits, weather and violation messages from 13 to 18 pixels, and walking prompts from 16 to 20. These settings are local and off by default. This is not a whole-menu font-scale setting or a screen-reader compatibility claim.

Banked Road Trip and Off-road checkpoints now use two validated generations in Godot’s local user data folder. The latest usable generation wins; pause writes only when a checkpoint changes or an alternate slot needs repair. A half-written temporary file is not a committed checkpoint. A readable M10 `m10_trip.cfg` is imported when new slots are absent and the original is left untouched. The new files are `trip-progress.json` and `trip-progress.json.bak`; either may be newest. The on-screen objective text reports recovery or a failed write. If neither generation can be read, or a newer format is present, the game leaves the files untouched. Back up the whole folder before attempting manual recovery. Do not intentionally corrupt a real player's save to run QA.

### Repeatable tests

From the checkout, with Godot 4.8 and a **fresh, isolated user data directory**, run:

```sh
godot --headless --path game -s ../tools/m13_qa_recovery.gd
godot --headless --path game -s ../tools/m13_qa_soak.gd
```

The recovery suite stages truncated, oversized, mismatched, future, legacy, temporary and unwritable generations, then exercises the actual menu, camera, pause and relaunch in `pass.tscn`. Look for `GHATLINE_M13_QA_RECOVERY_PASS` and a zero exit. The long drive steers the actual fixed-step vehicle through **two continuous paved laps in each of three regions**, with asynchronous production terrain generation, one upload per ordinary update, at most eight current cells and two pending jobs, and clean shutdown during an in-flight load. It runs without teleporting between laps. Look for `GHATLINE_M13_QA_SOAK_PASS` and the logged distance, elapsed simulated minutes and boundary count. This is a deterministic solver/streaming soak, not wall-clock play on a physical GPU or a claim about working-set size.

### Owner playtest

1. At 1280×720, enable both accessibility settings. Drive, brake and turn in chase view, then switch to cockpit/bonnet. The car should still move on its suspension; the steady horizon is for chase only. Switch the settings off/on to compare.
2. Start either Road Trip, bank a stop, pause, exit normally, relaunch and select that same trip. Verify the next stop and restored station. The other itinerary should not gain those stamps. Check both preferences survived.
3. For the long-drive check, cross region and cell boundaries and note any missing road or repeated stutter, especially on returning to the same place. Compare normal and lower resolutions; there is no locally measured HD 4600 FPS figure.

Local Godot 4.8 headless results: 28/28 recovery/comfort checks and 16/16 soak assertions. The latter simulated 62.65 km in 82.99 game minutes with 357 detected boundaries, ending both laps in each region at eight live cell nodes. These are simulation and object-count results, not hardware FPS/RAM readings. The legacy session script's abrupt shutdown on headless Linux reported one AudioStreamWAV and one AudioStreamPlaybackWAV at exit, also reproduced on the untouched M11.1 baseline.
