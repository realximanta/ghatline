shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One 128² packed linear data texture, not an albedo texture. Fixed budget: no
// loops, screen reads, normal maps, extra surfaces or transparencies.
uniform sampler2D surface_field : repeat_enable, filter_linear_mipmap;
varying vec3 world_p;
varying flat float kind;
varying vec2 course_axis;

// Analytic seams fade as they approach the size of a pixel.
float seam(float t, float width, float footprint) {
	float aa = max(0.009,footprint);
	return (1.0-smoothstep(width,width+aa,abs(fract(t+0.5)-0.5))) * (1.0-smoothstep(0.18,0.5,aa));
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2.x;
	vec3 wn = MODEL_NORMAL_MATRIX * NORMAL;
	course_axis = (abs(wn.x)+abs(wn.z) < 0.05) ? vec2(1.0,0.0) : normalize(vec2(-wn.z,wn.x));
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float rough = 0.95;
	if (kind > 0.5) {
		// The oblique coarse sample breaks repetition. The same field is shared
		// across streamed cells; no per-cell phase or discontinuous random seed.
		vec2 p = world_p.xz;
		vec2 oblique = vec2(dot(p,vec2(0.81,0.59)), dot(p,vec2(-0.59,0.81)));
		float broad = texture(surface_field, oblique * 0.034).g;
		if (kind < 1.5) {
			vec4 chip = texture(surface_field, p * 0.74);
			float grain = chip.r - 0.52;
			tint *= 0.91 + grain*0.51 + broad*0.15;
			tint += vec3(0.036,0.034,0.028) * smoothstep(0.69,0.89,chip.r);
			rough = 0.84;
		} else if (kind < 2.5) {
			vec4 grit = texture(surface_field, oblique * 0.72);
			tint *= 0.68 + grit.b*0.40 + grit.r*0.19 + broad*0.13;
			tint += vec3(0.044,0.039,0.028) * smoothstep(0.68,0.88,grit.b);
		} else if (kind < 3.5) {
			vec4 grass = texture(surface_field, p*0.29);
			float dry = smoothstep(0.47,0.72,broad*0.7+grass.g*0.3);
			tint *= mix(vec3(0.80,0.93,0.80),vec3(1.18,1.03,0.77),dry);
			tint *= 0.82 + 0.33*grass.a + 0.13*grass.g;
		} else if (kind < 4.5) {
			// Project real altitude into the chips so inclined rock reads as
			// tilted shale bedding rather than a flat overhead photograph.
			vec2 bedding = vec2(oblique.x*0.22, world_p.y*0.53+oblique.y*0.13);
			vec4 shard = texture(surface_field, bedding);
			tint *= mix(vec3(0.78,0.86,0.92),vec3(1.14,1.09,0.97),broad);
			tint *= 0.70 + shard.b*0.39 + shard.g*0.14;
		} else if (kind < 5.5) {
			vec4 drift = texture(surface_field, vec2(oblique.x*0.11,oblique.y*0.32));
			float crest = smoothstep(0.28,0.74,drift.g*0.57+broad*0.43);
			tint *= mix(vec3(0.77,0.83,0.90),vec3(1.02,1.01,0.98),crest);
			rough = 0.9;
		} else {
			// Tangent inferred from the model's face normal; no authored UV0 is
			// needed on walls, gables, or pitched roofs.
			vec2 face = vec2(dot(p,course_axis),world_p.y);
			if (kind < 6.5) {
				vec4 plaster = texture(surface_field,face*0.83);
				tint *= 0.89 + 0.13*plaster.r + 0.07*broad;
			} else if (kind < 7.5) {
				vec4 fibre = texture(surface_field,face*vec2(0.23,2.0));
				float row = face.y*4.1;
				float joint = seam(row,0.031,fwidth(row));
				tint *= 0.80 + 0.22*fibre.b + 0.13*fibre.g + 0.04*broad - 0.28*joint;
			} else {
				// Rows along constant altitude wrap pitched roofs and ridge lines.
				float row = face.y*7.0;
				float column = face.x*2.8 + mod(floor(row),2.0)*0.5;
				// Measure the footprint *before* staggering alternate courses.
				float cracks = max(seam(row,0.042,fwidth(row)),seam(column,0.028,fwidth(face.x*2.8)));
				vec4 slate = texture(surface_field,face*vec2(0.63,1.1));
				tint *= 0.86 + 0.14*slate.b + 0.065*broad - 0.28*cracks;
			}
		}
	}
	ALBEDO = clamp(tint,vec3(0.0),vec3(1.0));
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
