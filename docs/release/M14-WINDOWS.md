# GHATLINE · Windows x64 playtest

**This is a portable test build, not a published release.** Each milestone has its
own draft PR and artifact. Test M12 first, then M13, then M14. A passing Actions
check is not a pass on your PC. If something regresses, keep the last working ZIP
and report the first build that fails. Nothing needs to be merged to test it.

## First launch

1. In the PR, open the successful **Compatibility** run for the revision you are
   testing. Download its Windows x64 candidate, not a screenshot archive or the
   green build from a different revision.
2. Extract **all** files into a **new folder** named for the milestone. Keep
   `Ghatline.exe`, `Ghatline.pck`, `GhatlineWheel.exe`, and the docs together.
   Do not run the game from Explorer's ZIP preview. No installer, admin access,
   game engine, SDK, or developer tools are required to play.
3. Open `CANDIDATE.txt` and note the source commit; compare it with the run you
   selected. If comparing an archive SHA-256 with GitHub, use the hash for that
   exact downloaded file, not the extracted EXE or a ZIP nested inside it. For
   example, in PowerShell: `Get-FileHash -Algorithm SHA256 "C:\path\to\download.zip"`.
   A match identifies bytes; it is not a signature or an antivirus verdict.
   If Windows or a browser flags a file, leave it blocked while checking the
   source and warning. No security setting needs to be disabled.
4. Start **Ghatline.exe** (not the wheel helper). Select **Free Roam**, then
   **Start drive**. Tap **I** to start, **W** to accelerate, **A/D** to steer, and
   **S** to brake. **Esc** opens the menu. See `PLAY.txt` for the full controls.
5. Start at **1280×720** on Windows 10 with the i5-4440, Intel HD 4600 and 8 GB
   RAM. If needed, repeat at 960×540, then 854×480. Record each result separately.

**Protect your saves.** With the game closed, copy
`%APPDATA%\Godot\app_userdata\GHATLINE` to a separate backup folder before
trying another candidate. Different extracted folders can share this same game
profile. Use a spare Windows user for a truly clean first launch; don't delete
your normal save or test an older binary against it. To roll back, close the
game, open the previous known-good game folder and use a **copy** of its backup
if save formats differ. Removing the extracted program folder does not require
removing the AppData folder.

## What's in this candidate

| Milestone | What to try | What a CI build cannot establish |
| --- | --- | --- |
| **M12 · hardware controls** | Calibrate the steering wheel and pedals; try the clutch and shifter. Test unplug/reconnect at a stop and verify the ordinary keyboard still works. Try feedback only on a compatible force-feedback wheel and only after inputs work. | Actual axis ranges, pedal direction, gear mappings, feedback direction/strength and unplug behavior on your wheel. |
| **M13 · optimization and QA** | Repeat the same regional drive at the same resolution and settings. Cross streaming boundaries and stop at a facility; save/quit/reopen on a test profile. Check legibility, control access and recovery. | HD 4600 frame pacing, memory, accessibility for an individual player, and stability across a long physical session. |
| **M14 · Windows packaging** | Use a fresh folder on a clean Windows account, without an editor/developer runtime. Launch while offline; drive, exit, reopen, and check the saved state. Compare the included candidate ID and notices with the CI run. | Clean launch on your Windows installation, device/driver combinations, and your final release decision. |

No compatible wheel? Record **not tested** for that row, not “pass.” Do not enable
feedback until the wheel is secured, the car stationary, and you know how to turn
the output off. Keyboard play is independent of wheel hardware. A smoke test of
the helper on a CI machine without a wheel is not a certification.

## A short acceptance drive

Use one car and keep traffic density, mirrors, camera and weather the same for
each comparison. Try the Val Sera village and viaduct, Lago Bruma dam, and Col
Vetro ridge. Change from clear weather to rain or dusk once. Check steering,
sound, gear changes, road edges, arriving scenery, the HUD and saving/reopening.
For performance comparisons, note the Intel driver, preset, resolution,
measured frame times/FPS and working set **if available**; if you only see a
hitch, report the landmark and conditions instead of guessing a number.

| Record for each PR | Value |
| --- | --- |
| Milestone / commit from CANDIDATE.txt | |
| Windows version, renderer/driver, resolution and preset | |
| Controller / wheel / driver or “keyboard only” | |
| Route, conditions and length of drive | |
| Fresh launch / save-and-reopen / display / sound | |
| Hardware force feedback (pass, fail or not tested) | |
| First issue, reproduction steps and last good commit | |
| Owner decision (pass, fix required or untested) | |

A test result is not permission to tag, publish, or distribute publicly. A
separate owner decision is required for that. For provenance see
`THIRD-PARTY.md`, `ASSETS.md`, and `DEPENDENCIES.json`.
