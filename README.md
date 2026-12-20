<img src="./assets/readme/val-sera-cover.jpg" width="1200" alt="The orange Kaveri on a village road in Val Sera, captured in GHATLINE.">

# GHATLINE

**Indian-inspired cars. Alpine passes.** An offline Windows driving simulator where a wet descent, a sharp bend, and a missed downshift all ask something different of you.

[**Download for Windows**](https://github.com/realximanta/ghatline/releases/tag/v1.0.0) · [**Controls**](./tools/PLAY.txt) · [**Roadmap**](./ROADMAP.md)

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

1. Download [`GHATLINE-v1.0.0-Windows-x64.zip`](https://github.com/realximanta/ghatline/releases/download/v1.0.0/GHATLINE-v1.0.0-Windows-x64.zip). The [release page](https://github.com/realximanta/ghatline/releases/tag/v1.0.0) also includes the SHA-256 checksum.
2. Extract everything into a fresh folder. Keep `Ghatline.exe`, `Ghatline.pck`, and `GhatlineWheel.exe` together. Open `Ghatline.exe`, select **Free Roam**, and choose **Start drive**. You don't need the Godot editor to play.
3. Press **I** for ignition, **W** to accelerate, **S** to brake, and **A/D** to steer. **Q/E** change gears, **C** changes camera, and **Esc** opens the menu. The keyboard can use the automatic clutch.

Keyboard works without extra hardware. **Driver setup** calibrates supported wheels, pedals, and H-pattern shifters. Directional force feedback is optional and depends on the wheel and Windows driver. See the [hardware guide](./docs/testing/M12-controls.md) and [feedback limitations](./docs/testing/M12-feedback.md).

**Target setup:** Windows 10 x64, i5‑4440, Intel HD Graphics 4600, and 8 GB RAM. Start at **1280×720**; **960×540** and **854×480** are available. This is the development target, not a guaranteed frame rate.

## Project status

**v1.0.0 is available as a portable Windows x64 ZIP.** No installer is required. Development builds are still available through [Actions](https://github.com/realximanta/ghatline/actions/workflows/compat.yml?query=branch%3Amain). The project uses Godot 4.8's Compatibility renderer. To run from source, import [`game/project.godot`](./game/project.godot) in Godot 4.8, or run `godot --path game` from the repository root.

[Architecture](./ARCHITECTURE.md) · [Windows testing](./docs/release/M14-WINDOWS.md) · [Performance testing](./docs/benchmarks/M13.md) · [Asset credits](./ASSETS.md) · [Third-party notices](./docs/release/THIRD-PARTY.md)
