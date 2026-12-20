# M4 photographic Alpine daylight

`game/visual/mobile/alpine_day_sky.jpg` is a tone-mapped derivative of [Kloofendal 48d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) by **Greg Zaal** (original photograph) and **Jarod Guest** (sky edits). The [Poly Haven CC0 1.0 dedication](https://polyhaven.com/license) permits reuse, modification and redistribution. No screenshot or promotional image from a racing game is part of this asset.

- [Original 1024×512 Radiance HDR download](https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/1k/kloofendal_48d_partly_cloudy_puresky_1k.hdr). SHA-256: `fd94c84997b8a3c353b62c2125a9b44e19509956986a126e472684432a02d798`.
- Local derivative: `game/visual/mobile/alpine_day_sky.jpg`, 1024×512, 66,885 bytes. SHA-256: `8f6bbb64cfce734970177d0b7dd90e24fda42c94f7ab80407b5f5dcf4d9cef9e`.
- Processing: decoded linear RGBE; exposed to 0.85 at the upper-sky 70th luminance percentile, compressed highlights with a luminance shoulder, modestly raised colour separation, encoded sRGB as quality-89 JPEG. Only this derivative ships.
- Runtime: a single texture lookup in the sky pass; lower hemisphere is dark ground, not mirrored clouds. Fog, cloud cover and night derive from the real simulation. Two existing opaque backdrop draws carry the new folded ridges. Eco disables reflected lighting. Balanced/Detail prefilter a 32-pixel radiance cubemap, not screen-space or planar reflections. No frame-rate or thermal result is claimed for a physical phone.
