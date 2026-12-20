extends Node3D
const A = preload("res://alps.gd")
const Cell = preload("res://cell.gd")
const AlpineTrees = preload("res://visual/alpine_trees.gd")
const GroundMaterial = preload("res://visual/ground_material.gd")
var active := {}
var pending := {}
var material := StandardMaterial3D.new()
var cube := BoxMesh.new()
var crown: ArrayMesh
var ground_material: ShaderMaterial
const MAX_BUILDERS := 2
const NORMAL_UPLOADS_PER_TICK := 1
const OFFSETS := [0,1,-1,2,-2,3,-3,4]
var last_direction := 0
var last_cell := -1
var peak_active := 0
var peak_jobs := 0
var last_upload_count := 0
var target := []
var built := 0
var settled_skips := 0
var mobile_surface_detail := false
var mobile_alpine_relief := false

func _init() -> void:
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	crown = AlpineTrees.crown_mesh()
	crown.surface_set_material(0,material)
	ground_material = GroundMaterial.make()
	cube.material = material

func batch(parent: Node3D, mesh: Mesh, items: Array) -> void:
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i,items[i][0])
		mm.set_instance_color(i,items[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	parent.add_child(node)

func install(id: int,data: RefCounted) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = data.verts
	arr[Mesh.ARRAY_NORMAL] = data.normals
	arr[Mesh.ARRAY_COLOR] = data.colors
	arr[Mesh.ARRAY_TEX_UV2] = data.material_kinds
	var node := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	node.mesh = mesh
	node.material_override = ground_material
	add_child(node)
	batch(node,cube,data.boxes)
	batch(node,crown,data.pines)
	active[id] = [node,data.solids]
	built += 1
	peak_active = maxi(peak_active, active.size())
	last_upload_count += 1

# Call before changing the active region: running jobs read the same immutable
# region as the main thread. Join their work before discarding the old world.
func reset_region() -> void:
	for pair in pending.values():
		WorkerThreadPool.wait_for_task_completion(pair[0])
	pending.clear()
	for pair in active.values():
		remove_child(pair[0])
		pair[0].free()
	active.clear()
	target.clear()
	last_cell = -1
	last_direction = 0
	collision_wheel = -1
	collision_speed = 0.0

func load_at(s: float,direction := 1,instant := false) -> void:
	last_upload_count = 0
	var id := posmod(floori(s/A.CELL),A.COUNT)
	var travel := -1 if direction < 0 else 1
	# A settled window cannot require a job, upload or eviction. Avoid allocating
	# pending.keys() and walking both target loops on every 60 Hz physics tick.
	if not instant and id == last_cell and travel == last_direction and pending.is_empty() and active.size() == OFFSETS.size():
		settled_skips += 1
		return
	if id!=last_cell or travel!=last_direction or instant:
		last_cell = id
		last_direction = travel
		target.clear()
		for step in OFFSETS:
			target.append(posmod(id+travel*step,A.COUNT))
		for old in active.keys():
			if not old in target:
				# Detach immediately, including collision proxies. Reversals and
				# repeated instant jumps in one frame cannot pile up live meshes.
				var node: Node = active[old][0]
				remove_child(node)
				node.free()
				active.erase(old)
	# First retire stale jobs. Never block ordinary driving on an unfinished
	# build. Then spend a single upload per tick, always nearest the driver.
	for key in pending.keys():
		if not key in target and (instant or WorkerThreadPool.is_task_completed(pending[key][0])):
			WorkerThreadPool.wait_for_task_completion(pending[key][0])
			pending.erase(key)
	for key in target:
		if not pending.has(key):
			continue
		var job: int = pending[key][0]
		if instant or (last_upload_count < NORMAL_UPLOADS_PER_TICK and WorkerThreadPool.is_task_completed(job)):
			WorkerThreadPool.wait_for_task_completion(job)
			install(key,pending[key][1])
			pending.erase(key)
	for key in target:
		if active.has(key) or pending.has(key):
			continue
		if not instant and pending.size() >= MAX_BUILDERS:
			break
		var data := Cell.new()
		if instant:
			data.build(key,mobile_surface_detail,mobile_alpine_relief)
			install(key,data)
		else:
			pending[key] = [WorkerThreadPool.add_task(data.build.bind(key,mobile_surface_detail,mobile_alpine_relief)),data]
			peak_jobs = maxi(peak_jobs,pending.size())

func _exit_tree() -> void:
	for pair in pending.values():
		WorkerThreadPool.wait_for_task_completion(pair[0])
	pending.clear()
	if mobile_alpine_relief and ground_material != null:
		ground_material.set_shader_parameter("m4_asphalt", null)
		ground_material.set_shader_parameter("m4_rock", null)

var collision_wheel := -1
var collision_speed := 0.0

func constrain(car,s: float) -> void:
	collision_wheel = -1
	collision_speed = 0.0
	var x := A.offset_at(car.position,s)
	var min_x := -29.0
	var max_x := 29.0+A.spur(s)
	if A.bridge(s) or A.tunnel(s):
		min_x = -4.3
		max_x = 4.3
	if x<min_x or x>max_x:
		car.position += A.right(s)*(clampf(x,min_x,max_x)-x)
		car.speed *= 0.86
		car.lateral = 0
	for delta in [-1,0,1]:
		var key := posmod(floori(s/200)+delta,A.COUNT)
		if not active.has(key):
			continue
		for item in active[key][1]:
			var diff: Vector3 = car.position-item[0]
			diff.y = 0
			var radius: float = item[1]+1.0
			if diff.length_squared()<radius*radius:
				var normal: Vector3 = diff.normalized()
				var velocity := Vector3(-float(car.lateral),0.0,-float(car.speed)).rotated(Vector3.UP,float(car.yaw))
				var approach := maxf(0.0,-velocity.dot(normal))
				if approach > collision_speed:
					collision_speed = approach
					var local_normal := normal.rotated(Vector3.UP,-float(car.yaw))
					collision_wheel = (0 if local_normal.z > 0.0 else 2) + (0 if local_normal.x > 0.0 else 1)
				car.position += normal*(radius-diff.length())
				car.speed *= -0.12
				car.lateral = 0
