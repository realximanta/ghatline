# GHATLINE Android M2 · driving fidelity test

Vivo Y11 5G reference: Dimensity 6300, 4 GB RAM, 1600×720 panel. These are choices for the test, not a measured result:

| Preset | Internal viewport | Effects | Intended use |
|---|---:|---|---|
| Eco | 800×360 | Sun shadows off; shorter camera draw distance | Heat or stutter fallback |
| Balanced (default) | 1040×468 | Limited-distance shadows | Start here; 30 FPS cap |
| Detail | 1280×576 | Longer shadows, 2× MSAA | Try after Balanced is stable |

The on-screen controls keep the same relative sizing across quality presets. The steering wheel is progressive near the centre; both input modes allow full low-speed lock and less steering travel at higher speed. Gas and brake build progressively; pressing Brake cuts held touch Gas immediately. Actual vehicle simulation is unchanged on Windows and remains at 60 physics ticks per second.

Mobile audio uses original, offline-synthesized exhaust, loaded intake, and road layers. RPM controls pitch, throttle controls the mix, and the road layer responds to speed and surface. Engine stop and pause clear the sound. Pause can cycle Full, Soft, and Off. This is not an engine recording.

## Phone acceptance

1. Extract the APK from the Actions artifact. These are debug-signed playtest builds. If Android rejects the update because the test key changed, uninstall only the earlier **GHATLINE Playtest** app, then install the new APK (playtest settings reset).
2. Start in **Balanced**. Use both steering modes. Make a slow tight turn at the village, then a gentle correction at higher speed near the viaduct. Try braking while holding Gas and verify the car stays controllable.
3. Compare **Detail** with **Balanced** on the same road. Use **Eco** if Balanced is not smooth. Note camera, location, stutter and heat after several minutes.
4. Listen on your phone speaker: start and idle, accelerate in first gear, shift to second, lift off, drive onto gravel, and pause. Compare against M1 or Windows if convenient. Sound preference and device performance require a physical test.

This remains a single-car/single-route test. Nothing is published or merged.
