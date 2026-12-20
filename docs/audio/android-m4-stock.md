# M4 Android: source recordings

Three compact mono loops (24 kHz, 16-bit PCM) ship inside the APK. No network,
telemetry, service credentials, additional audio plug-ins or streaming are needed.
The M2 procedural intake/rolling layers remain; the original engine layer returns
to full volume if either stock engine file cannot be loaded.

All three sources are explicitly offered by their authors under the
[Creative Commons Zero 1.0 Universal dedication](https://creativecommons.org/publicdomain/zero/1.0/).
These tracks are not recordings of a GHATLINE vehicle; the Kaveri is fictional.

| In-game file | Original creator, licence evidence and source | Source SHA-256 | Distributed SHA-256 |
|---|---|---|---|
| `game/audio/m4/idle.wav` | seth-m, [warm 1.6 L inline-four idle](https://freesound.org/people/seth-m/sounds/269771/), [HQ Ogg](https://cdn.freesound.org/previews/269/269771_3366749-hq.ogg), CC0 | `c7d96109a55578023d565a0261bf8fb0d17d0278cb9eb87f8db8bf2d180bb799` | `fcd57696794fbcf7b883103c89c48c079dd48b4ee805aedd4a9b68c59bd4a7e7` |
| `game/audio/m4/under_load.wav` | domasx2, [Racing car engine sound loops](https://opengameart.org/content/racing-car-engine-sound-loops), [loop_2_0.wav](https://opengameart.org/sites/default/files/loop_2_0.wav), CC0. The author adapted a public-domain startup sample; this is a pitched loop, **not** a separate field recording of full throttle. | `e26bef6f1804670aba02b6b9a8c5485cf05a6a1e902a5a50c098230ace49967f` | `82180a74d5fbf7233472d5e693d767bb65b6e6f45647d85eb0aa1ccd5ba1739f` |
| `game/audio/m4/tyre_scrub.wav` | Dorian CLAIR, [Screeching tires 1](https://bigsoundbank.com/screeching-tires-1-s2368.html), [FLAC](https://bigsoundbank.com/UPLOAD/flac/2368.flac), CC0 | `b1eeeb80f18aa6722a7316d9f95ced2b179a0e53fb89177584f93db46e83efa6` | `65e8b794e30c7db4aec092bfdaff0016ca646c7a55f43ab7cac9a5d5bdc24c37` |

**Edits.** Sources were decoded to mono at 24 kHz, trimmed (idle 0.06–2.27 s,
engine 0.00–0.666 s, tyres 0.18–1.66 s), high-pass filtered at 38 Hz, DC removed,
loop-crossfaded (90/35/120 ms respectively) and headroom-normalized. Nothing plays
simply because the user taps a button. Engine-running state, filtered RPM and
actual load govern the two engine layers. Road surface, wheel slip and speed
gate the scrub; no dry-rubber squeal over grass, gravel, ice or snow.

For the other three vehicles the original FleetTones profiles remain distinct; the recorded rubber scrub is shared. No Kaveri petrol sample plays over the Satpura diesel.
