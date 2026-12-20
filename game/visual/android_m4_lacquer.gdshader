shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// An original one-lobe paint finish. The broad horizon/sky bands represent
// distant surroundings, not real-time ray tracing. No reflection camera,
// samplers, extra geometry passes or loops; local lights and shadows remain.
uniform vec4 pigment : source_color = vec4(0.74, 0.22, 0.105, 1.0);
uniform vec4 sky_glint : source_color = vec4(0.65, 0.77, 0.86, 1.0);
uniform float lacquer_amount : hint_range(0.0, 1.0) = 0.55;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n));
	float horizon = 0.08 + 0.13 * r.x - 0.06 * r.z;
	float strip = smoothstep(horizon - 0.06, horizon + 0.05, r.y)
			* (1.0 - smoothstep(horizon + 0.08, horizon + 0.38, r.y));
	float grazing = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float clear = (0.055 + 0.3 * grazing * grazing + 0.28 * strip) * lacquer_amount;
	ALBEDO = mix(pigment.rgb * (0.76 + 0.24 * smoothstep(-0.25, 0.32, r.y)), sky_glint.rgb, clear);
	ROUGHNESS = 0.21;
	METALLIC = 0.18;
	SPECULAR = 0.63;
}
