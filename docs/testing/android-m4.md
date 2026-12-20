# GHATLINE Android M4 playtest

This is a separate, offline ARM64 Android test app. A debug signature is for
sideloading this exact CI build, not a public Android release. It can coexist
with the M3 playtest. Read APK-info.txt for the source commit.

## Compare on the vivo Y11 5G

1. Start with **Balanced**, the same steering mode and sensitivity in both
   builds, and the Kaveri in Val Sera. Drive out of the village and towards the
   viaduct. Try chase and cockpit cameras.
2. Look for continuous texture on the road/shoulders, distinct rock strata,
   sky definition, the tyres' grounding, and natural separation of ridges.
   A reference thumbnail is visual direction, not a promised FPS benchmark.
3. Listen to idle, pull away normally, brake and corner. Engine level must not
   jump when leaving idle, and tyre scrub should not fire on every turn.
4. Repeat the route for ten minutes. Note recurring stutter, heat or audio
   clipping. Try Eco if Balanced struggles; try Detail only after Balanced
   is comfortable. Automated raster checks do not measure your phone's FPS
   or temperature.
