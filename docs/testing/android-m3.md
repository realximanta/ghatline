# GHATLINE Android M3 · Alpine visual pass
This offline ARM64 playtest keeps M2 driving and audio and upgrades how the Kaveri and Val Sera look. It does not expand the vehicle roster or claim measured phone performance.

- **Atmosphere:** two original low-poly mountain layers on the existing sky; a late-afternoon sun, limited local shadows, existing depth fog, and Filmic grading on Balanced/Detail. Detail experiments with restrained glow and 2× MSAA.
- **Kaveri:** original roof and rear trim, functional high brake lamp, and shaped steering wheel on the real cockpit rack. The existing body, working dials, glass, and collisions remain.
- **Road and verges:** worn paint, tarmac aggregate and gravel transitions; slope-sensitive terrain tones and streamed low-poly foliage and rocks. No new colliders.
- **HUD:** circular live speed and RPM information with a gear display; the touch input and settings from M2 are retained.

Start on **Balanced** (1040×468). **Eco** (800×360) cuts the effects budget. **Detail** (1280×576) is optional. These are internal viewports for the Vivo Y11 5G's landscape screen, not guaranteed frame rates. The mobile build still targets a 30 FPS cap.

Install the new APK next to M2: M3 has its own playtest package ID, `io.github.realximanta.ghatline.playtest.m3`. Your old installation and its own settings remain intact. The same M3 debug package may need reinstalling if a future CI build uses a new test certificate.

Try chase and cockpit views, drive from the village to the viaduct, brake in chase view, and compare Balanced versus Detail at the same landmark. Note noticeable stutter or heat, and whether the new gauges are readable. Headless and desktop-rendered screenshots do not establish GPU speed on the phone.
