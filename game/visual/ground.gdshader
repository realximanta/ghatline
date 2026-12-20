shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One 128² packed linear data texture, not an albedo texture. Fixed budget: no
// loops, screen reads, normal maps, extra surfaces or transparencies.
uniform bool mobile_surface_detail = false;
// Optional M4-only photographic diffuse maps. The desktop renderer never samples these.
uniform bool m4_alpine = false;
uniform sampler2D m4_asphalt : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D m4_rock : source_color, repeat_enable, filter_linear_mipmap;
varying float signed_road_x;
varying float slope_up;
uniform sampler2D surface_field : repeat_enable, filter_linear_mipmap;
// These affect rendering only; road grip runs in the vehicle simulation.
uniform float scenic_wetness : hint_range(0.0,1.0) = 0.0;
uniform float scenic_snow : hint_range(0.0,1.0) = 0.0;
uniform float scenic_wind : hint_range(0.0,1.0) = 0.0;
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
	signed_road_x = UV2.y;
	slope_up = abs(normalize(wn).y);
	course_axis = (abs(wn.x)+abs(wn.z) < 0.05) ? vec2(1.0,0.0) : normalize(vec2(-wn.z,wn.x));
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float rough = 0.95;
	float shine = 0.25;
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
			// Damp aggregate darkens unevenly rather than becoming a
			// mirror. Use existing texture data for pooled wheel tracks.
			float damp = scenic_wetness * smoothstep(0.24,0.82,0.69*chip.g+0.31*broad);
			tint *= mix(vec3(1.0),vec3(0.58,0.70,0.77),damp);
			rough = mix(0.84,0.31,damp);
			shine += damp * 0.26;
			if (mobile_surface_detail) {
				// Shallow aggregate relief. Both offset samples use the existing
				// 128px mipmapped packed data tile, not another texture or pass.
				vec2 texel = vec2(1.0/128.0,0.0);
				float gx = texture(surface_field, p*0.74 + texel).r - chip.r;
				float gz = texture(surface_field, p*0.74 + texel.yx).r - chip.r;
				NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(-gx,0.0,-gz)*0.18);
				float crack = (1.0-smoothstep(0.008,0.026,abs(broad-0.49))) * smoothstep(0.50,0.70,chip.g);
				float edge = smoothstep(4.26,4.64,abs(signed_road_x) + (broad-0.5)*0.45);
				tint = mix(tint*(1.0-0.20*crack),vec3(0.38,0.33,0.25)*(0.65+0.42*chip.b),edge*0.85);
				rough = clamp(rough + (chip.g-0.5)*0.15 + edge*0.07,0.18,1.0);
				if (m4_alpine) {
					vec3 stone = texture(m4_asphalt,oblique*0.27).rgb;
					float asphalt = dot(stone,vec3(0.30,0.58,0.12));
					// Two scale bands: warm mineral speckle close to the car,
					// long worn tracks that stay legible around far curves.
					float tracks = 1.0-smoothstep(0.19,0.55,min(abs(abs(signed_road_x)-1.25),abs(abs(signed_road_x)-3.1)));
					float lane = 1.0-0.12*tracks;
					tint = tint*(0.62+0.20*broad) + (mix(vec3(asphalt),stone,0.30)*0.49)*lane*(1.0-damp*0.56);
					tint *= lane;
				}
			}
		} else if (kind < 2.5) {
			vec4 grit = texture(surface_field, oblique * 0.72);
			tint *= 0.68 + grit.b*0.40 + grit.r*0.19 + broad*0.13;
			tint += vec3(0.044,0.039,0.028) * smoothstep(0.68,0.88,grit.b);
		} else if (kind < 3.5) {
			vec4 grass = texture(surface_field, p*0.29);
			float dry = smoothstep(0.47,0.72,broad*0.7+grass.g*0.3);
			tint *= mix(vec3(0.80,0.93,0.80),vec3(1.18,1.03,0.77),dry);
			tint *= 0.82 + 0.33*grass.a + 0.13*grass.g;
			float gild = smoothstep(0.42,0.79,0.81*broad+0.19*grass.b);
			tint *= mix(vec3(0.85,0.94,0.94),vec3(1.11,1.06,0.82),gild);
			if (mobile_surface_detail) {
				// Local slope plus irregular broad noise dissolves horizontal
				// grass/stone bands without another triplanar sample.
				float exposure = smoothstep(0.14,0.47,1.0-slope_up + (broad-0.48)*0.30);
				tint = mix(tint,vec3(0.47,0.45,0.39)*(0.61+grass.b*0.64),exposure*0.83);
			}
			float powder = scenic_snow * smoothstep(0.27,0.80,broad*0.64+grass.a*0.36);
			tint = mix(tint,vec3(0.71,0.78,0.81),powder*0.65);
		} else if (kind < 4.5) {
			// Project real altitude into the chips so inclined rock reads as
			// tilted shale bedding rather than a flat overhead photograph.
			vec2 bedding = vec2(oblique.x*0.22, world_p.y*0.53+oblique.y*0.13);
			vec4 shard = texture(surface_field, bedding);
			tint *= mix(vec3(0.78,0.86,0.92),vec3(1.14,1.09,0.97),broad);
			tint *= 0.70 + shard.b*0.39 + shard.g*0.14;
			if (m4_alpine) {
				// Vertical world projection follows the bedding up the cutting rather
				// than smearing a top-down map down a nearly vertical cliff.
				vec2 cliff_uv = vec2(dot(p,course_axis),world_p.y*0.94 + oblique.x*0.15)*0.32;
				vec3 face = texture(m4_rock,cliff_uv).rgb;
				float rock_luma = dot(face,vec3(0.30,0.58,0.12));
				tint = mix(tint,mix(vec3(rock_luma),face,0.46),0.65)*(0.88+0.22*broad);
			}
			float strata = smoothstep(0.51,0.74,shard.g*0.70+broad*0.30);
			tint *= mix(vec3(0.86,0.93,1.01),vec3(1.10,1.04,0.90),strata);
		} else if (kind < 5.5) {
			vec4 drift = texture(surface_field, vec2(oblique.x*0.11,oblique.y*0.32));
			float crest = smoothstep(0.28,0.74,drift.g*0.57+broad*0.43);
			tint *= mix(vec3(0.77,0.83,0.90),vec3(1.02,1.01,0.98),crest);
			rough = 0.9;
		} else if (kind > 9.5) {
			// Only ribbons marked as road paint opt in; signals stay readable.
			float paint = texture(surface_field,p*0.89).r;
			float chipout = smoothstep(0.64,0.84,paint*0.76+broad*0.24);
			tint *= 0.92 - 0.53*chipout;
			rough = 0.84;
		} else if (kind > 8.5) {
			// Opaque lake and river. One packed texture lookup with slow
			// advected wavelets; no reflections buffer or extra draw pass.
			vec2 flow = oblique * vec2(0.23,0.49) + vec2(0.031,-0.016) * TIME * (0.8+scenic_wind);
			vec4 ripple = texture(surface_field,flow);
			float crest = smoothstep(0.52,0.77,0.68*ripple.g+0.32*ripple.r);
			tint *= mix(vec3(0.78,0.89,0.96),vec3(1.08,1.14,1.17),broad);
			tint += vec3(0.085,0.102,0.106) * crest * (0.55+scenic_wind*0.45);
			rough = mix(0.30,0.56,scenic_wind);
			shine = 0.64;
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
	SPECULAR = shine;
}
