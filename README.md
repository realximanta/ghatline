<img src="./assets/readme/alpine-pass.svg" width="1120" alt="Illustrated key art for GHATLINE: a compact car on a winding Alpine road at dusk.">

# GHATLINE

**Indian-inspired cars. Alpine passes.** An offline Windows driving simulator where a wet descent, a sharp bend, and a missed downshift all ask something different of you.

[**Windows playtest builds**](https://github.com/realximanta/ghatline/actions/workflows/compat.yml?query=branch%3Amain) · [**Controls**](./tools/PLAY.txt) · [**Roadmap**](./ROADMAP.md)

## What you can drive

- **Four cars, four ways through the same bend.** Take the compact Kaveri, touring hatchback Konkan, Nilgiri crossover, or Satpura off-roader. Drive with an automatic clutch or manage the gears and clutch yourself. Fuel, tyre condition, and road grip matter.
- **Three fictional Alpine regions.** Work your way through Val Sera's village and viaduct, trace Lago Bruma's shoreline, or climb to Col Vetro's high ridge. Rain, snow, fog, and the day–night cycle change the drive.
- **Five modes, all offline.** Explore in Free Roam, follow a Road Trip itinerary, ford shallow water in Off-road, earn fares and pay for upkeep in Career, or practice in Driving School.

## From the game

![Lago Bruma's dam, lake and mountain road in GHATLINE.](./assets/readme/lago-bruma-dam.jpg)

*Lago Bruma · 720p in-engine capture.*

![The road crossing the Col Vetro high ridge in GHATLINE.](./assets/readme/col-vetro-ridge.jpg)

*Col Vetro · 720p in-engine capture. Both stills come from the [Windows integration run’s scene captures](https://github.com/realximanta/ghatline/actions/runs/50524665585); they are not hardware benchmarks.*

## Take a first drive

1. Open [Compatibility builds for `main`](https://github.com/realximanta/ghatline/actions/workflows/compat.yml?query=branch%3Amain), choose a successful run, and download **GHATLINE-M14-Windows-x64-candidate** under **Artifacts**. GitHub may require sign-in, and artifacts expire.
2. Extract everything into a fresh folder. Keep `Ghatline.exe`, `Ghatline.pck`, and `GhatlineWheel.exe` together. Open `Ghatline.exe`, select **Free Roam**, and choose **Start drive**. You don't need the Godot editor to play.
3. Press **I** for ignition, **W** to accelerate, **S** to brake, and **A/D** to steer. **Q/E** change gears, **C** changes camera, and **Esc** opens the menu. The keyboard can use the automatic clutch.

Keyboard works without extra hardware. **Driver setup** calibrates supported wheels, pedals, and H-pattern shifters. Directional force feedback is optional and depends on the wheel and Windows driver. See the [hardware guide](./docs/testing/M12-controls.md) and [feedback limitations](./docs/testing/M12-feedback.md).

**Target setup:** Windows 10 x64, i5‑4440, Intel HD Graphics 4600, and 8 GB RAM. Start at **1280×720**; **960×540** and **854×480** are available. This is the development target, not a guaranteed frame rate.

## Project status

Windows playtest builds are available through Actions. **No public release or installer has been published.** The project uses Godot 4.8's Compatibility renderer. To run from source, import [`game/project.godot`](./game/project.godot) in Godot 4.8, or run `godot --path game` from the repository root.

[Architecture](./ARCHITECTURE.md) · [Windows testing](./docs/release/M14-WINDOWS.md) · [Performance testing](./docs/benchmarks/M13.md) · [Asset credits](./ASSETS.md) · [Third-party notices](./docs/release/THIRD-PARTY.md)
