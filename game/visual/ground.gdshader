shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One 128² packed linear data texture, not an albedo texture. Fixed budget: no
// loops, screen reads, normal maps, extra surfaces or transparencies.
uniform bool mobile_surface_detail = false;
// Optional M4-only photographic diffuse maps. The desktop renderer never samples these.
uniform bool m4_alpine = false;
uniform sampler2D m4_asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D m4_rock : source_color, repeat_enable, filter_linear_mipmap;
varying float signed_road_x;
varying float slope_up;
varying vec3 surface_normal_world;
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

// Mineral aggregate shared by road, gravel apron and meadow verge. All three
// paths sample the same world-space field; streaming cannot restart the pattern.
vec3 m5_gravel(float broad, vec4 chip) {
	float veins = smoothstep(0.32, 0.70, broad * 0.70 + chip.g * 0.30);
	vec3 aggregate = mix(vec3(0.126,0.120,0.105), vec3(0.225,0.208,0.171), veins);
	return aggregate * (0.71 + 0.35 * chip.b + 0.24 * chip.r);
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2.x;
	vec3 wn = MODEL_NORMAL_MATRIX * NORMAL;
	signed_road_x = UV2.y;
	surface_normal_world = normalize(wn);
	slope_up = abs(surface_normal_world.y);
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
				if (m4_alpine) {
					// The surface is one layer, including tyre wear. Keep the photo's
					// natural grit but independently grade it as dark mineral asphalt.
					vec3 stone = texture(m4_asphalt,oblique*0.23).rgb;
					float asphalt = dot(stone,vec3(0.30,0.58,0.12));
					float x = abs(signed_road_x);
					// A slightly drifting wheel path and intermittent tar-sealed joint.
					// Feather small features at a pixel footprint; no new samplers.
					float px = max(0.015, fwidth(signed_road_x));
					float run = x + (broad-0.50)*0.42;
					float track_d = min(abs(run-1.20),abs(run-3.02));
					float tracks = (1.0-smoothstep(0.10,0.57+px,track_d))*(1.0-smoothstep(0.32,0.94,px));
					// Tar repairs are sporadic and fairly straight. Separating the
					// placement field from the bend avoids one oscillating black line.
					float repairs = texture(surface_field,p*0.011+vec2(0.41,0.27)).g;
					float offset = signed_road_x + 2.36 - (broad-0.5)*0.54;
					float coverage = 1.0-smoothstep(0.015,0.042+px,abs(offset));
					float joint = coverage*smoothstep(0.56,0.71,repairs)*(1.0-smoothstep(0.06,0.17,px));
					float edge = smoothstep(4.07,4.61,x+(broad-0.50)*0.59+(chip.b-0.5)*0.09);
					float resurfaced = smoothstep(0.42,0.72,0.55*repairs+0.45*broad);
					vec3 mix_stone = mix(vec3(asphalt),stone,0.24);
					vec3 travelled = (vec3(0.10,0.103,0.103)+mix_stone*0.46)*(0.90+0.16*broad);
					travelled *= (1.0-(0.08+0.10*broad)*tracks)*(1.0-0.06*resurfaced-0.15*joint);
					float base_shade = clamp(0.45+COLOR.r*2.1,0.68,1.0);
					tint = mix(travelled*base_shade,m5_gravel(broad,chip),edge)*(1.0-damp*0.37);
					rough = clamp(rough+(chip.g-0.5)*0.12-tracks*(0.05+0.10*damp)-0.05*resurfaced+edge*0.07,0.18,1.0);
					shine = 0.15+damp*0.25;
				} else {
					// Previous Android milestones retain their original grading.
					vec2 texel = vec2(1.0/128.0,0.0);
					float gx = texture(surface_field, p*0.74 + texel).r - chip.r;
					float gz = texture(surface_field, p*0.74 + texel.yx).r - chip.r;
					NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(-gx,0.0,-gz)*0.18);
					float crack = (1.0-smoothstep(0.008,0.026,abs(broad-0.49))) * smoothstep(0.50,0.70,chip.g);
					float edge = smoothstep(4.26,4.64,abs(signed_road_x) + (broad-0.5)*0.45);
					tint = mix(tint*(1.0-0.20*crack),vec3(0.38,0.33,0.25)*(0.65+0.42*chip.b),edge*0.85);
					rough = clamp(rough + (chip.g-0.5)*0.15 + edge*0.07,0.18,1.0);
				}
			}
		} else if (kind < 2.5) {
			if (m4_alpine && kind > 2.06) {
				vec4 shared_chip = texture(surface_field,p*0.74);
				tint = m5_gravel(broad,shared_chip) * (1.0 - scenic_wetness*0.19);
				shine = 0.11;
			} else {
				vec4 grit = texture(surface_field, oblique * 0.72);
				tint *= 0.68 + grit.b*0.40 + grit.r*0.19 + broad*0.13;
				tint += vec3(0.044,0.039,0.028) * smoothstep(0.68,0.88,grit.b);
				if (m4_alpine) {
					tint *= vec3(0.55,0.49,0.41);
					shine = 0.11;
				}
			}
		} else if (kind < 3.5) {
			vec4 grass = texture(surface_field, p*0.29);
			float dry = smoothstep(0.47,0.72,broad*0.7+grass.g*0.3);
			tint *= mix(vec3(0.80,0.93,0.80),vec3(1.18,1.03,0.77),dry);
			tint *= 0.82 + 0.33*grass.a + 0.13*grass.g;
			float gild = smoothstep(0.42,0.79,0.81*broad+0.19*grass.b);
			tint *= mix(vec3(0.85,0.94,0.94),vec3(1.11,1.06,0.82),gild);
			if (m4_alpine) {
				// Bottle-green shadow, dry straw and exposed earth describe patch
				// type, not the unbounded saturated light of the previous palette.
				float patch = smoothstep(0.34,0.69,0.61*broad+0.39*grass.g);
				float exposure = smoothstep(0.20,0.56,1.0-slope_up+(grass.b-0.50)*0.35);
				vec3 vegetation = mix(vec3(0.115,0.135,0.078),vec3(0.199,0.181,0.107),patch);
				vegetation *= (0.73+0.37*grass.r+0.19*grass.a);
				// Preserve a little of the original regional/camera-invariant tint.
				tint = mix(vegetation,tint*0.30,0.19);
				tint = mix(tint,vec3(0.19,0.158,0.117)*(0.70+0.35*grass.b),exposure*0.63);
				if (kind > 3.06 && abs(signed_road_x)<8.1) {
					// Keep a little loose stone up to the verge, then let grass reclaim
					// it in an irregular 0.5–2.5 m apron, not a rigid ochre stripe.
					vec4 shared_chip = texture(surface_field,p*0.74);
					float lip = abs(signed_road_x) + (broad-0.5)*1.35 + (shared_chip.g-0.5)*0.56;
					float growth = smoothstep(5.80,7.24,lip);
					tint = mix(m5_gravel(broad,shared_chip)*(1.0-scenic_wetness*0.19),tint,growth);
				}
				shine = 0.06;
			} else if (mobile_surface_detail) {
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
				// Blend two fixed world projections so the cliff texture doesn't
				// restart on every flat triangle or stretch down the face.
				vec2 w = abs(surface_normal_world.xz)+vec2(0.06);
				float x_weight = w.x/(w.x+w.y);
				vec2 yz = vec2(p.y+world_p.y*0.18,world_p.y-p.y*0.36)*0.26;
				vec2 xz = vec2(p.x+world_p.y*0.12,world_p.y+p.x*0.33)*0.32;
				vec3 face = mix(texture(m4_rock,xz).rgb,texture(m4_rock,yz).rgb,x_weight);
				float luma = dot(face,vec3(0.30,0.58,0.12));
				float mineral = clamp((luma-0.14)*1.47,0.02,0.92);
				vec3 stone_tint = mix(vec3(0.102,0.097,0.084),vec3(0.34,0.307,0.254),mineral);
				float cracks = smoothstep(0.40,0.59,0.61*broad+0.39*shard.g);
				stone_tint *= 0.78+0.27*cracks;
				// Moss hugs shallow bedding rather than painting isolated green triangles.
				float moss = (1.0-smoothstep(0.35,0.82,1.0-slope_up))*smoothstep(0.49,0.70,broad);
				tint = mix(stone_tint,vec3(0.130,0.151,0.083),moss*0.48);
				shine = 0.08;
			} else {
				float strata = smoothstep(0.51,0.74,shard.g*0.70+broad*0.30);
				tint *= mix(vec3(0.86,0.93,1.01),vec3(1.10,1.04,0.90),strata);
			}
		} else if (kind < 5.5) {
			vec4 drift = texture(surface_field, vec2(oblique.x*0.11,oblique.y*0.32));
			float crest = smoothstep(0.28,0.74,drift.g*0.57+broad*0.43);
			tint *= mix(vec3(0.77,0.83,0.90),vec3(1.02,1.01,0.98),crest);
			rough = 0.9;
			if (m4_alpine) {
				tint *= 0.61+0.13*crest;
				shine = 0.10;
			}
		} else if (kind > 9.5) {
			// Only ribbons marked as road paint opt in; signals stay readable.
			float paint = texture(surface_field,p*0.89).r;
			float chipout = smoothstep(0.64,0.84,paint*0.76+broad*0.24);
			tint *= 0.92 - 0.53*chipout;
			if (m4_alpine && kind > 10.06) {
				// Narrow stripes are warm painted aggregate, not luminous tape.
				// Occluded flecks and worn edges reveal asphalt without alpha/discard.
				float rim = smoothstep(0.50,0.98,abs(signed_road_x));
				float scuff = smoothstep(0.53,0.71,broad*0.61+paint*0.39);
				float freckle = smoothstep(0.65,0.84,paint);
				float missing = clamp(0.025 + rim*(0.13+scuff*0.34)+scuff*0.20+freckle*0.17,0.0,0.78);
				tint = mix(tint*vec3(0.81,0.81,0.78),vec3(0.125,0.128,0.124),missing);
			}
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
