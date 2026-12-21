extends "res://android_m3_atmosphere.gd"
## M4: a real cloud plate, affordable sky reflections and two modeled Alpine ridge bands.
## The parent still supplies streaming-anchor movement and preset/post-processing limits.
const PLATE := preload("res://visual/mobile/alpine_day_sky.jpg")
const SKY_SHADER := preload("res://visual/mobile/alpine_day_sky.gdshader")
const SIDES := 96
var plate_mat: ShaderMaterial
var _proc: ProceduralSkyMaterial
var _last_weather := PackedInt32Array()
var applied := 0
var quality := -1

func bind(env: Environment, anchor: Node3D) -> void:
	super.bind(env, anchor)
	_proc = env.sky.sky_material as ProceduralSkyMaterial
	# Reuse the sky already owned by Environment. Replacing a sky while it is
	# waiting for its first GLES render can orphan its queued radiance allocations.
	var sky: Sky = env.sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	plate_mat = ShaderMaterial.new()
	plate_mat.shader = SKY_SHADER
	plate_mat.set_shader_parameter("plate", PLATE)
	sky.sky_material = plate_mat
	for i in bands.size():
		bands[i].mesh = _relief(242.0 + 52.0 * i, i)
		bands[i].name = "AlpineRelief%d" % i
	set_tier(1)
	apply_weather({"daylight":1.0, "cloud":0.1})

func set_tier(tier: int) -> void:
	super.set_tier(tier)
	if not is_instance_valid(environment):
		return
	quality = clampi(tier, 0, 2)
	# Reflections use the low-frequency sky cube, never planar/SSR/probe rendering.
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if quality == 0 else Environment.REFLECTION_SOURCE_SKY
	# Let terrain albedo, not crushed display blacks, set contrast. Eco uses
	# the cheaper linear curve, so leave a little extra highlight headroom.
	environment.tonemap_exposure = 0.96 if quality > 0 else 0.92
	environment.adjustment_contrast = 1.012
	environment.adjustment_saturation = 1.00

func apply_weather(state: Dictionary, sun: DirectionalLight3D = null) -> void:
	if plate_mat == null:
		return
	var day := clampf(float(state.get("daylight", 1.0)), 0.0, 1.0)
	var storm := clampf(maxf(float(state.get("rain", 0.0)), maxf(float(state.get("snow", 0.0)), maxf(float(state.get("fog", 0.0)), (float(state.get("cloud", 0.1)) - 0.10) / 0.90))), 0.0, 1.0)
	# Fog below the skyline conveys depth. Compatibility otherwise fogs the
	# entire backdrop at the far plane, effectively hiding the photographic sky.
	var fog := clampf(float(state.get("fog", 0.0)), 0.0, 1.0)
	var range_m := clampf(float(state.get("visibility_m", 420.0)), 25.0, 2000.0)
	var haze := _proc.sky_horizon_color if _proc != null else Color("c2d5d7")
	var zen := _proc.sky_top_color if _proc != null else Color("486e9b")
	var dry := day * (1.0 - storm)
	var hour := fposmod(float(state.get("hour", 15.0)), 24.0)
	var sun_up := sin((hour - 6.0) * TAU / 24.0)
	var twilight := (1.0 - smoothstep(0.03, 0.52, absf(sun_up))) * dry
	# Match the warm-gray lower atmosphere to the sky; reserve deep blue for
	# the upper vault. This avoids a blue card behind the green near-bank.
	var blue_haze := haze.lerp(Color("a2b7c1"), dry * (0.61 - twilight * 0.42))
	environment.fog_sky_affect = lerpf(0.015, 0.30, fog)
	environment.fog_light_color = blue_haze
	environment.fog_light_energy = lerpf(0.37, 0.79, day)
	environment.fog_sun_scatter = 0.023 * dry
	environment.fog_density = clampf(lerpf(0.52, 1.05, maxf(storm, fog)) / range_m, 0.00055, 0.033)
	# A single existing diffuse ambient term stands in for broad sky/earth
	# bounce; no light, probe, cubemap refresh or screen-space pass is added.
	var fill := Color("9daecb").lerp(Color("c4d1ce"), day)
	fill = fill.lerp(Color("b5c3da"), twilight * 0.56)
	environment.ambient_light_color = fill.lerp(Color("c7cdd2"), storm * 0.64)
	environment.ambient_light_energy = lerpf(0.17, 0.50, day) + 0.095 * storm * day
	if is_instance_valid(sun):
		# Use absolute values: weather keys can be unchanged next frame. Do not
		# repeatedly multiply inherited light values or change its direction.
		sun.light_energy = smoothstep(-0.01, 0.55, sun_up) * 0.86 * (1.0 - 0.70 * storm)
		# Keep the contact shadow authored under each tyre and the existing
		# directional shadows, but stop storm daylight producing hard black ink.
		sun.shadow_opacity = lerpf(0.80, 0.46, storm)
		sun.light_color = Color("fff0d9").lerp(Color("ffb781"), twilight).lerp(Color("d4e2ec"), storm * 0.72)
	# Quantize the photographic sky settings to avoid redundant cube refreshes.
	var key := PackedInt32Array([roundi(day * 12), roundi(storm * 12), _rgb4(blue_haze), _rgb4(zen)])
	if key == _last_weather:
		return
	_last_weather = key
	applied += 1
	plate_mat.set_shader_parameter("light_level",day)
	plate_mat.set_shader_parameter("storm_level",storm)
	plate_mat.set_shader_parameter("haze",blue_haze)
	plate_mat.set_shader_parameter("zenith",zen)
	for i in bands.size():
		var mat := bands[i].material_override as StandardMaterial3D
		mat.albedo_color = Color("252e49").lerp(Color.WHITE, day).lerp(Color("b4c2cd"), storm * day * 0.30)

static func _rgb4(c: Color) -> int:
	return (roundi(c.r * 15) << 8) | (roundi(c.g * 15) << 4) | roundi(c.b * 15)

static func _ridge_y(a: float, i: int) -> float:
	var p := 1.45 * float(i)
	var massif := pow(0.5 + 0.5 * cos(3.0 * a + p), 1.65)
	var spur := pow(0.5 + 0.5 * cos(5.0 * a - p + 0.90 * sin(2.0*a)), 3.0)
	var crag := pow(0.5 + 0.5 * sin(11.0 * a + p + 0.55 * cos(3.0*a)), 3.5)
	var saddle := 6.0*cos(2.0*a + p)
	return 9.0 + 19.0*i + (37.0 + 10.0*i)*massif + 23.0*spur + 12.0*crag + saddle

static func _vertex(a: float, r: float, i: int, row: int) -> Vector3:
	var h := _ridge_y(a, i)
	var shoulder := sin(6.0*a + 2.0*i) + 0.44*cos(11.0*a-i)
	match row:
		0: return _point(a, r - 57.0 + 14.0*shoulder, -39.0)
		1: return _point(a + 0.032*sin(7.0*a-i), r - 27.0 + 11.0*shoulder, h*(0.25 + 0.17*sin(8.0*a)))
		2: return _point(a - 0.015*cos(9.0*a+i), r - 9.0 + 6.0*shoulder, h*(0.72 + 0.12*sin(11.0*a+float(i))))
	return _point(a, r + 7.0 + 4.0*shoulder, h)

static func _swatch(i: int, row: int, a: float) -> Color:
	# Shared edge colours avoid the old per-sector streaks. Sparse upper snow
	# and cool folds are vertex colours, requiring no extra texture or material.
	var face := 0.5+0.5*cos(11.0*a + 1.1*sin(4.0*a) + 1.9*i)
	var stone := Color("354b53").lerp(Color("798b8f"),face) if i==0 else Color("5c7590").lerp(Color("8da8bb"),face)
	var foothill := Color("2f473d") if i==0 else Color("577586")
	if row == 0: return foothill
	if row == 1: return foothill.lerp(stone,0.49)
	var snow := smoothstep(45.0+12.0*i,67.0+12.0*i,_ridge_y(a,i))*smoothstep(0.53,0.91,face)
	return stone.lerp(Color("bac8cb"),snow*(0.17 if row==2 else 0.68))

static func _relief(r: float, i: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in SIDES:
		var a := TAU*float(s)/SIDES
		var b := TAU*float(s+1)/SIDES
		for row in 3:
			for corner in [0,2,3,0,3,1]:
				var side := b if corner%2==1 else a
				var band := row + (1 if corner>=2 else 0)
				st.set_color(_swatch(i,band,side))
				st.add_vertex(_vertex(side,r,i,band))
	return st.commit()
