# GHATLINE Android M1 · Touch drive
Android ARM64 test APK, not a public release. Play offline with the Kaveri on the original Val Sera loop. Traffic is off, the sky is fixed at noon, and the Android render cap is 30 FPS; that does not measure or guarantee phone performance.

1. Extract the GitHub Actions download and install the APK on your own phone. The playtest package ID is `io.github.realximanta.ghatline.playtest`. Builds use an ephemeral test signing key, so a later test APK may require uninstalling the previous playtest first (which resets its local settings).
2. Tap **Start drive**. The Kaveri cranks automatically. Hold **Gas** and steer; hold **Brake** to slow down. **+** and **−** change gear with the existing assisted clutch. **Ignition** restarts or stops the engine. **View** cycles the camera; **Reset** recovers the car.
3. Open **Pause** to switch between a drag steering wheel and left/right buttons and to cycle sensitivity. Try both while holding Gas, then switch apps and return to check that held inputs have been cleared.
4. Share the phone model, whether you can drive past the village into the next bend, and any stutter, control misses, UI overlap, or install failure.

CI drives the actual Godot scene with synthetic multi-touch, checks the desktop startup, and verifies the APK signature, package and ARM64 contents. This is not a physical-device or GPU performance test. Wider mode/vehicle/route parity comes after this baseline passes on a phone.
