extends Node3D
## Lightweight camera-centred weather for the Compatibility renderer. No simulation
## runs when paused or disabled. Each kind is a single instanced draw, without
## alpha blending, shadows or per-frame particle allocation.
const RAIN_CAP := 192
const SNOW_CAP := 112
const SPAN := Vector3(26.0, 14.0, 26.0)
const WEATHER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 camera_offset;
uniform vec3 right_axis = vec3(1.0,0.0,0.0);
uniform float elapsed_seconds = 0.0;
uniform bool flake = false;
varying flat float variation;
void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 span = vec3(26.0,14.0,26.0);
	float t = elapsed_seconds;
	vec3 drift;
	float w;
	float h;
	if (flake) {
		drift = vec3(0.55*t + sin(t*1.5 + seed.w*20.0)*0.36, -(1.0+seed.w*0.8)*t, 0.17*t);
		w = 0.04 + seed.w*0.06;
		h = w;
	} else {
		drift = vec3(1.7*t, -(9.0+seed.w*3.0)*t, 0.26*t);
		w = 0.026 + seed.w*0.021;
		h = 0.33 + seed.w*0.31;
	}
	vec3 p = mod(seed.xyz*span + drift - camera_offset + span*0.5, span) - span*0.5;
	float size_factor = smoothstep(1.0, 2.3, length(p));
	// Near the recycling boundary, shrink out rather than popping at the edge.
	vec3 room = span*0.5 - abs(p);
	size_factor *= smoothstep(0.0,1.4,min(room.x,min(room.y,room.z)));
	vec2 quad = UV - vec2(0.5);
	VERTEX = p + size_factor*(right_axis * quad.x*w + vec3(flake ? 0.0 : -0.14,1.0,0.0)*quad.y*h);
	variation = seed.w;
}
void fragment() {
	if (flake && abs(UV.x-0.5)+abs(UV.y-0.5)>0.5) { discard; }
	ALBEDO = flake ? mix(vec3(0.74,0.80,0.86),vec3(0.99),variation) : mix(vec3(0.36,0.46,0.55),vec3(0.63,0.72,0.78),variation);
}
"""
var rain_batch: MultiMeshInstance3D
var snow_batch: MultiMeshInstance3D
var enabled := true
# Visual-only; the weather simulation and surface grip never read this budget.
var budget := 1.0
var elapsed := 0.0

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shader := Shader.new()
	shader.code = WEATHER_SHADER
	var quad := QuadMesh.new()
	rain_batch = _batch("Rain", RAIN_CAP, 76431, shader, quad, false)
	snow_batch = _batch("Snow", SNOW_CAP, 93017, shader, quad, true)

func _batch(label: String, cap: int, fixed_seed: int, shader: Shader, quad: QuadMesh, flake: bool) -> MultiMeshInstance3D:
	var inst := MultiMeshInstance3D.new()
	inst.name = label
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("flake", flake)
	inst.material_override = mat
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_custom_data = true
	pool.mesh = quad
	pool.instance_count = cap
	pool.visible_instance_count = 0
	pool.custom_aabb = AABB(-SPAN*0.5 - Vector3.ONE, SPAN + Vector3.ONE*2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = fixed_seed
	for i in cap:
		pool.set_instance_transform(i, Transform3D.IDENTITY)
		pool.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	inst.multimesh = pool
	inst.visible = false
	add_child(inst)
	return inst

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_hide_all()

func _hide_all() -> void:
	for batch: MultiMeshInstance3D in [rain_batch,snow_batch]:
		if is_instance_valid(batch):
			batch.multimesh.visible_instance_count = 0
			batch.visible = false

func update_weather(dt: float, camera: Camera3D, rain: float, snow: float, active: bool = true) -> void:
	if not is_node_ready() or not enabled or not active or not is_instance_valid(camera) or not camera.is_inside_tree():
		_hide_all()
		return
	var nr := clampi(roundi(RAIN_CAP * budget * clampf(rain,0.0,1.0)),0,RAIN_CAP)
	var ns := clampi(roundi(SNOW_CAP * budget * clampf(snow,0.0,1.0)),0,SNOW_CAP)
	if nr == 0 and ns == 0:
		_hide_all()
		return
	elapsed += clampf(dt,0.0,0.2)
	var pos := camera.global_position
	global_position = pos
	var offset := Vector3(fposmod(pos.x,SPAN.x),fposmod(pos.y,SPAN.y),fposmod(pos.z,SPAN.z))
	var axis := camera.global_transform.basis.x
	axis.y = 0.0
	axis = axis.normalized() if axis.length_squared() > 0.0001 else Vector3.RIGHT
	_update_batch(rain_batch,nr,offset,axis)
	_update_batch(snow_batch,ns,offset,axis)

func _update_batch(batch: MultiMeshInstance3D, count: int, offset: Vector3, axis: Vector3) -> void:
	batch.multimesh.visible_instance_count = count
	batch.visible = count > 0
	if count > 0:
		var mat := batch.material_override as ShaderMaterial
		mat.set_shader_parameter("camera_offset",offset)
		mat.set_shader_parameter("right_axis",axis)
		mat.set_shader_parameter("elapsed_seconds",elapsed)
