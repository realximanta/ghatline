shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// An original one-lobe paint finish. The broad horizon/sky bands represent
// distant surroundings, not real-time ray tracing. No reflection camera,
// samplers, extra geometry passes or loops; local lights and shadows remain.
uniform vec4 pigment : source_color = vec4(0.68, 0.22, 0.07, 1.0);
uniform vec4 sky_glint : source_color = vec4(0.65, 0.77, 0.86, 1.0);
uniform float lacquer_amount : hint_range(0.0, 1.0) = 0.55;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n));
	float horizon = 0.08 + 0.13 * r.x - 0.06 * r.z;
	float strip = smoothstep(horizon - 0.06, horizon + 0.05, r.y)
			* (1.0 - smoothstep(horizon + 0.08, horizon + 0.38, r.y));
	float grazing = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float clear = (0.11 * grazing * grazing + 0.16 * strip) * lacquer_amount;
	// Tint the broad clearcoat response rather than mixing in a pastel sky
	// layer; retain real environment reflections as a thin, sharp lobe.
	vec3 lacquer = pigment.rgb * (0.72 + 0.28 * smoothstep(-0.20, 0.36, r.y));
	ALBEDO = lacquer * (1.0 + strip * 0.16) + sky_glint.rgb * clear * vec3(0.30, 0.17, 0.10);
	ROUGHNESS = 0.29;
	METALLIC = 0.07;
	SPECULAR = 0.37;
}
