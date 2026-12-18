extends RefCounted

# Reuse the M4 procedural sky and its sole unshadowed directional light. No new
# viewports, postprocessing, volumetric fog, textures, or per-car lights.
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
	var key := PackedInt32Array([roundi(hour*60.0),roundi(day*160.0),roundi(rain*100.0),
		roundi(mist*100.0),roundi(snow*100.0),roundi(overcast*100.0),roundi(12000.0/visibility_m)])
	if key == _last:
		return
	_last = key
	updates += 1
	var phase := (hour-6.0)*TAU/24.0
	var elevation := sin(phase)
	var horizon_glow := clampf(1.0-absf(elevation)/0.38,0.0,1.0)
	var cloud := maxf(overcast,maxf(rain*0.92,maxf(snow*0.88,mist*0.67)))
	var dawn := horizon_glow*(1.0-cloud)
	var zenith := Color("0c162e").lerp(Color("387fba"),day)
	var horizon := Color("202a42").lerp(Color("d8e6e9"),day)
	horizon = horizon.lerp(Color("de9069"),dawn*0.86)
	zenith = zenith.lerp(Color("1d2533").lerp(Color("768498"),day),cloud)
	horizon = horizon.lerp(Color("30384a").lerp(Color("cdd3d6"),day),cloud)
	var ground := Color("151c27").lerp(Color("677462"),day)
	ground = ground.lerp(Color("3d4550").lerp(Color("abb5c1"),day),snow*0.65)
	if _sky != null:
		_sky.sky_top_color = zenith
		_sky.sky_horizon_color = horizon
		_sky.ground_horizon_color = horizon
		_sky.ground_bottom_color = ground
	_env.background_color = horizon
	_env.ambient_light_color = Color("9cafdd").lerp(Color("e4effc"),day).lerp(Color("c3cbd0"),cloud*0.35)
	_env.ambient_light_energy = lerpf(0.22,0.54,day) + 0.06*cloud*day
	_env.fog_light_color = horizon
	_env.fog_light_energy = lerpf(0.38,1.0,day)
	_env.fog_density = clampf(1.05/visibility_m,0.0007,0.033)
	_sun.rotation_degrees = Vector3(-elevation*61.0,hour*15.0-180.0,0.0)
	_sun.light_color = Color("fff1d3").lerp(Color("ffab72"),dawn).lerp(Color("d0dfec"),cloud*0.65)
	_sun.light_energy = smoothstep(-0.01,0.55,elevation)*1.13*(1.0-0.76*cloud)

