extends RefCounted

# Reuse the M4 procedural sky and its sole unshadowed directional light. No new
# viewports, postprocessing, volumetric fog, runtime noise, or per-car lights.
# One baked cloud-coverage map feeds the sky material's existing cover slot.
const Alps = preload("res://alps.gd")
# Locally authored colour keys, sRGB, in route order. Cooler/silver highlights on
# Col Vetro, warmer mineral haze at Lago Bruma, blue-green foothills in Val Sera.
# These are presentation keys only. A palette must never change sight distance.
const REGION_IDS := ["val_sera", "lago_bruma", "col_vetro"]
const TOP := [Color("#436c93"), Color("#41799c"), Color("#365d82")]
const HORIZON := [Color("#c2d5d7"), Color("#c0d9d8"), Color("#d5dce2")]
const FLOOR := [Color("#677468"), Color("#667e73"), Color("#707b85")]
const FILL := [Color("#c9daeb"), Color("#c6dde3"), Color("#c8d9f3")]
const CIRRUS_PATH := "res://visual/alpine_cirrus.png"
var _env: Environment
var _sun: DirectionalLight3D
var _sky: ProceduralSkyMaterial
var _last := PackedInt32Array()
var updates := 0

func bind(environment: Environment, sun: DirectionalLight3D) -> void:
	_env = environment
	_sun = sun
	_sky = null
	if _env != null and _env.sky != null:
		_sky = _env.sky.sky_material as ProceduralSkyMaterial
		if _sky != null:
			# Broad blue vault, tighter warm horizon, small aureole instead of bloom.
			_sky.sky_curve = 0.32
			_sky.ground_curve = 0.21
			_sky.sun_angle_max = 10.0
			_sky.sun_curve = 0.24
			# A raw checkout without imported assets still gets a complete gradient.
			if ResourceLoader.exists(CIRRUS_PATH, "Texture2D"):
				_sky.sky_cover = load(CIRRUS_PATH) as Texture2D
	_last.clear()
	if _env == null:
		return
	_env.fog_enabled = true
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.0
	# Avoid regenerating image-based lighting during the changing sky cycle.
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

func apply(state: Dictionary) -> void:
	if _env == null or not is_instance_valid(_sun):
		return
	var hour := fposmod(float(state.get("hour",12.0)),24.0)
	var day := clampf(float(state.get("daylight",1.0)),0.0,1.0)
	var rain := clampf(float(state.get("rain",0.0)),0.0,1.0)
	var mist := clampf(float(state.get("fog",0.0)),0.0,1.0)
	var snow := clampf(float(state.get("snow",0.0)),0.0,1.0)
	var overcast := clampf(float(state.get("cloud",0.0)),0.0,1.0)
	var visibility_m := clampf(float(state.get("visibility_m",600.0)),25.0,2000.0)
	# Quantize small changes to avoid redundant material updates.
	var region := maxi(0, REGION_IDS.find(Alps.region_id))
	var key := PackedInt32Array([region,roundi(hour*60.0),roundi(day*160.0),roundi(rain*100.0),
		roundi(mist*100.0),roundi(snow*100.0),roundi(overcast*100.0),roundi(12000.0/visibility_m)])
	if key == _last:
		return
	_last = key
	updates += 1
	var phase := (hour-6.0)*TAU/24.0
	var elevation := sin(phase)
	var horizon_glow := clampf(1.0-absf(elevation)/0.38,0.0,1.0)
	var cloud := maxf(overcast,maxf(rain*0.92,maxf(snow*0.88,mist*0.67)))
	# The clear valley keeps a blue-grey veil behind warm sunlit rock. Low sun
	# changes its hue, not the visibility value used by driving or AI.
	var dawn := horizon_glow*(1.0-cloud)
	var sunset := smoothstep(12.0,17.0,hour)
	var low_sun := Color("f7c098").lerp(Color("efa47c"),sunset)
	# Separate the lower atmosphere from the zenith. Clear twilight retains a
	# cobalt vault above the warm horizon; rain inhibits the narrow afterglow.
	var twilight := horizon_glow*(1.0-cloud)*smoothstep(-0.18,0.04,elevation)
	var zenith := Color("101a34").lerp(TOP[region],day)
	zenith = zenith.lerp(Color("596783"),twilight*0.21)
	var horizon := Color("303b56").lerp(HORIZON[region],day)
	horizon = horizon.lerp(low_sun,dawn*0.89)
	# Rain forms a graphite ceiling; snowy overcast has a pale silver ceiling.
	var storm_top := Color("64778b").lerp(Color("8497ac"),snow)
	storm_top = storm_top.darkened(0.16*rain*day)
	zenith = zenith.lerp(Color("202735").lerp(storm_top,day),cloud)
	horizon = horizon.lerp(Color("303847").lerp(Color("b9c8ce").lerp(Color("dbe2e6"),snow),day),cloud)
	var ground := Color("17202c").lerp(FLOOR[region],day)
	ground = ground.lerp(Color("414b55").lerp(Color("b1bec6"),day),snow*0.65)
	if _sky != null:
		_sky.sky_top_color = zenith
		_sky.sky_horizon_color = horizon
		_sky.ground_horizon_color = horizon
		_sky.ground_bottom_color = ground
		var ice_color := Color("e0e7e7").lerp(low_sun,dawn*0.8)
		# Cirrus disperses into the overcast and disappears at night. Opacity
		# is bounded; this slot is additive in Godot's Compatibility sky.
		ice_color.a = day*(0.18+0.14*dawn)*(1.0-0.86*cloud)*(1.0-mist)
		_sky.sky_cover_modulate = ice_color
	_env.background_color = horizon
	# Cool bounced light keeps relief legible against low, warm direct light.
	# Modulate the existing ambient term, not a second lamp or a screen effect.
	var fill := Color("a5b5d9").lerp(FILL[region],day)
	fill = fill.lerp(Color("b5c1e3"),twilight*0.50)
	_env.ambient_light_color = fill.lerp(Color("c1cbd3"),cloud*0.56)
	_env.ambient_light_energy = lerpf(0.22,0.48,day) + 0.10*cloud*day
	_env.fog_light_color = horizon
	_env.fog_light_energy = lerpf(0.38,1.0,day)*(1.0-0.08*rain)
	_env.fog_sun_scatter = day*(1.0-cloud)*lerpf(0.035,0.15,horizon_glow)
	_env.fog_density = clampf(1.05/visibility_m,0.0007,0.033)
	_sun.rotation_degrees = Vector3(-elevation*61.0,hour*15.0-180.0,0.0)
	_sun.light_color = Color("fff1dc").lerp(Color("ffb781"),dawn).lerp(Color("d4e2ec"),cloud*0.72)
	_sun.light_energy = smoothstep(-0.01,0.55,elevation)*1.13*(1.0-0.76*cloud)

