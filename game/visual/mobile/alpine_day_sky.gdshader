shader_type sky;
// Single sampled photographic sky; no TIME, screen textures, scattering rays or noise loops.
uniform sampler2D plate : source_color, repeat_enable, filter_linear;
uniform vec4 haze : source_color = vec4(0.74, 0.81, 0.85, 1.0);
uniform vec4 zenith : source_color = vec4(0.24, 0.38, 0.58, 1.0);
uniform float light_level : hint_range(0.0, 1.0) = 1.0;
uniform float storm_level : hint_range(0.0, 1.0) = 0.0;
void sky() {
	// A chase camera sees a very shallow strip above the road. Project a
	// higher part of the sky plate into that strip so clouds stay legible.
	vec2 plate_uv = vec2(SKY_COORDS.x, clamp(SKY_COORDS.y * 0.73 + 0.067, 0.0, 0.49));
	vec3 photo = texture(plate, plate_uv).rgb;
	float elevation = max(EYEDIR.y, 0.0);
	float gradient = smoothstep(0.0, 0.7, elevation);
	vec3 vault = mix(haze.rgb, zenith.rgb, gradient);
	float weather_mix = (1.0 - smoothstep(0.07, 0.70, light_level) * (1.0 - storm_level));
	float sep = dot(photo, vec3(0.24, 0.66, 0.10));
	// On a rainy day retain cloud relief in closer values; no bright noon sun at night.
	vec3 ceiling = vault * mix(1.0, 0.81 + 0.29 * sep, storm_level * light_level);
	vec3 upper = mix(photo, ceiling, weather_mix);
	upper = mix(haze.rgb, upper, mix(0.20, 0.98, smoothstep(0.0, 0.105, elevation)));
	// Sky-only capture has a mirrored lower hemisphere. Replace it with dark earth
	// so bottom body panels reflect ground rather than a second bank of clouds.
	vec3 earth = mix(zenith.rgb * vec3(0.22, 0.25, 0.20), haze.rgb, smoothstep(-0.38, 0.0, EYEDIR.y));
	COLOR = mix(earth, upper, smoothstep(-0.03, 0.018, EYEDIR.y));
}
