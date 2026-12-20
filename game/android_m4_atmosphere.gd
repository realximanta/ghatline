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
	environment.tonemap_exposure = 1.02 if quality > 0 else 1.0
	environment.adjustment_contrast = 1.045
	environment.adjustment_saturation = 1.035

func apply_weather(state: Dictionary) -> void:
	if plate_mat == null:
		return
	var day := clampf(float(state.get("daylight", 1.0)), 0.0, 1.0)
	var storm := clampf(maxf(float(state.get("rain", 0.0)), maxf(float(state.get("snow", 0.0)), maxf(float(state.get("fog", 0.0)), (float(state.get("cloud", 0.1)) - 0.10) / 0.90))), 0.0, 1.0)
	# Reuse the simulation's actual horizon/zenith, which already vary by time and region.
	# Quantization bounds reflection-cubemap refreshes while the weather is interpolating.
	var haze := environment.fog_light_color
	var zen := _proc.sky_top_color if _proc != null else Color("486e9b")
	var key := PackedInt32Array([roundi(day * 12), roundi(storm * 12), _rgb4(haze), _rgb4(zen)])
	if key == _last_weather:
		return
	_last_weather = key
	applied += 1
	plate_mat.set_shader_parameter("light_level",day)
	plate_mat.set_shader_parameter("storm_level",storm)
	plate_mat.set_shader_parameter("haze",haze)
	plate_mat.set_shader_parameter("zenith",zen)
	for i in bands.size():
		var mat := bands[i].material_override as StandardMaterial3D
		mat.albedo_color = Color("252e49").lerp(Color.WHITE, day).lerp(Color("b4c2cd"), storm * day * 0.30)

static func _rgb4(c: Color) -> int:
	return (roundi(c.r * 15) << 8) | (roundi(c.g * 15) << 4) | roundi(c.b * 15)

static func _ridge_y(a: float, i: int) -> float:
	var p := 1.7 * float(i)
	var massif := 0.5 + 0.5 * cos(3.0 * a + p)
	var spur := 1.0 - absf(sin(5.0 * a - p))
	var notch := absf(sin(13.0 * a + p))
	return 26.0 + 23.0*i + 45.0*massif + 31.0*spur + 8.5*notch + 5.0*cos(23.0*a-p)

static func _vertex(a: float, r: float, i: int, row: int) -> Vector3:
	var h := _ridge_y(a, i)
	match row:
		0: return _point(a, r-14.0, -28.0)
		1: return _point(a+0.013*sin(7.0*a), r-6.0, h*(0.38 + 0.11*sin(8.0*a)))
		2: return _point(a, r, h*(0.81 + 0.14*sin(11.0*a+float(i))))
	return _point(a, r+2.0, h)

static func _swatch(i: int, row: int, a: float) -> Color:
	# Crest-side sun catches folded blue-grey scree; sparse snow in the upper gullies.
	var face := 0.5+0.5*cos(11.0*a + 1.1*sin(4.0*a) + 1.9*i)
	var stone := Color("566c71").lerp(Color("a2abad"),face) if i==0 else Color("8398a4").lerp(Color("b8c6cb"),face)
	var foothill := Color("506862") if i==0 else Color("839da5")
	if row == 0: return foothill
	if row == 1: return foothill.lerp(stone,0.55)
	var snow := smoothstep(70.0+12.0*i,98.0+12.0*i,_ridge_y(a,i))*smoothstep(0.32,0.85,face)
	return stone.lerp(Color("e3e6df"),snow*(0.35 if row==2 else 0.88))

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
				st.set_color(_swatch(i,band,(a+b)*0.5))
				st.add_vertex(_vertex(side,r,i,band))
	return st.commit()
