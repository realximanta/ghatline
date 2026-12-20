extends Node3D
## Original, low-cost mountain backdrop. Two static, opaque meshes, no
## textures or collision bodies. Reuses the existing world sky and single sun.
const SECTORS := 56
var bands: Array[MeshInstance3D] = []
var environment: Environment
var flying_anchor: Node3D

func bind(env: Environment, anchor: Node3D) -> void:
	environment = env
	flying_anchor = anchor
	for i in 2:
		var band := MeshInstance3D.new()
		band.name = "AlpineBackdrop%s" % i
		band.mesh = _ridge(242.0 + float(i) * 52.0, i)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color("86a3b5") if i == 0 else Color("abc2ce")
		band.material_override = mat
		add_child(band)
		bands.append(band)
	_process(0.0)

func set_tier(tier: int) -> void:
	if not is_instance_valid(environment):
		return
	if bands.size() == 2:
		bands[1].visible = tier > 0
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC if tier > 0 else Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = 1.12 if tier > 0 else 1.0
	# Compatibility's glow is limited to the highest preset, with emissive
	# highlights after tonemapping. Keep the broad valley free of bloom.
	environment.glow_enabled = tier == 2
	environment.glow_intensity = 0.14
	environment.glow_hdr_threshold = 1.22
	environment.adjustment_enabled = tier > 0
	environment.adjustment_contrast = 1.035
	environment.adjustment_saturation = 1.045
	if environment.sky.sky_material is ProceduralSkyMaterial:
		var sky := environment.sky.sky_material as ProceduralSkyMaterial
		sky.sun_angle_max = 7.0
		sky.sun_curve = 0.22
		sky.sky_curve = 0.38

func _process(_dt: float) -> void:
	if not is_instance_valid(flying_anchor) or not is_inside_tree():
		return
	var anchor := flying_anchor.global_position
	# Silhouettes behave like distant scenery, rather than entering chunks.
	global_position = Vector3(anchor.x, anchor.y - 14.0, anchor.z)

static func _point(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)

static func _height(angle: float, layer: int) -> float:
	var n := float(layer)
	var broad := 0.5 + 0.5 * sin(angle * 3.0 + n * 1.58)
	var ridged := pow(absf(sin(angle * 9.0 + 1.1 + n)), 1.8)
	return (44.0 + n * 30.0) + broad * 34.0 + ridged * (13.0 + n * 10.0) + 6.0 * cos(angle * 17.0 + n)

static func _ridge(radius: float, layer: int) -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := Color("c3d5df")
	var high := Color("f1f5f4")
	for i in SECTORS:
		var a := TAU * float(i) / SECTORS
		var b := TAU * float(i + 1) / SECTORS
		var ap := _point(a, radius, _height(a, layer))
		var bp := _point(b, radius, _height(b, layer))
		var af := _point(a, radius, -20.0)
		var bf := _point(b, radius, -20.0)
		builder.set_color(low)
		builder.add_vertex(af)
		builder.set_color(high)
		builder.add_vertex(ap)
		builder.add_vertex(bp)
		builder.set_color(low)
		builder.add_vertex(af)
		builder.set_color(high)
		builder.add_vertex(bp)
		builder.set_color(low)
		builder.add_vertex(bf)
	return builder.commit()
