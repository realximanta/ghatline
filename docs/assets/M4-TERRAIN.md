# Android M4 field materials

Two published diffuse maps, downloaded once from their artist-maintained Poly Haven catalogue. The game never contacts a texture service at runtime. Only downsized diffuse images ship; use [Poly Haven's CC0 terms](https://polyhaven.com/license) for these two assets, not for the rest of GHATLINE.

|Asset and supplier|Original source (1024 × 1024 JPEG)|Source SHA-256|Shipped derivative / SHA-256|
|---|---|---|---|
|[Asphalt 01 — Poly Haven](https://polyhaven.com/a/asphalt_01)|[JPG](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/asphalt_01/asphalt_01_diff_1k.jpg)|99b6f6bdfbd09279f3f550ac9593336df541aa2319537566eeb3e737d8512010|game/visual/m4/asphalt_01.jpg · 43e3de11e60cc91ad0870f8ea8104305f17d46957d16f05543b71832176a9a3a|
|[Rock Face 03 — Poly Haven](https://polyhaven.com/a/rock_face_03)|[JPG](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face_03/rock_face_03_diff_1k.jpg)|ea48e0e47ad42c8bd312476178b1248ec66f0eb19156a26a1c222f2a40caaf2d|game/visual/m4/rock_face_03.jpg · cb0bc16324dffacaccdd90834b7ff097f16e8e0b33df67d8fa19d737ada67eb2|

Derivatives: RGB; Pillow Lanczos resize to 512 × 512; JPEG quality 85, optimized, no chroma subsampling. They share the existing one-pass ground shader, not a terrain-wide stack of normal/roughness maps. The two source JPEG derivatives total 114,563 bytes; not a claim of GPU memory or phone performance.
