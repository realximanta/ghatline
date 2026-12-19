# GHATLINE M11 — expanded Alpine world

- Candidate branch `feat/m11-expanded-world` is stacked on the separate M10 game-modes candidate, which was approved for parallel development together after the owner's M9.1 PC playtest. No merge, tag or release.
- Free Roam has two new selectable regions: Lago Bruma and Col Vetro, adding 18.13 km of paved loops and 4.06 km of gravel alternatives. Roads do not connect between regions. Original Val Sera route, mode anchors, traffic and passengers are retained; the new regions support exploration, mapped facilities, fuel and service.
- Streamer bounds: up to eight resident cells, two in-flight builds and three draw nodes per cell under the tested ring policy. Great care was taken not to extrapolate geometry payload to physical GPU frame rate or process memory. See ASSETS.md for provenance and PLAY.txt for controls.
- Preserve Godot Compatibility. The scene suite tests menu switching, cross-region state isolation, and live pump fueling. The route suite drives four complete asphalt and mixed laps. M11.1 environmental realism/cinematic polish is separate; this branch does not include it.
