extends RefCounted
## Fictional coachwork for M9. Authored directly in Kaveri's local coordinate
## frame (rear axle at z=0). The mount owner applies vehicle dimensions.
## No new colliders, lights, cameras, moving-door children or per-frame work.
const TRIM_NAME := "M9Coachwork"
const ORIGINAL := &"m9_original_trim_override"
static var _coachwork := {}

static func apply(body: Node3D, profile_id: String) -> void:
	var old := body.get_node_or_null(NodePath(TRIM_NAME))
	if is_instance_valid(old):
		body.remove_child(old)
		old.free()
	_restore(body)
	if profile_id not in ["nilgiri", "satpura", "konkan"]:
		return
	var crossover := profile_id == "nilgiri"
	var sport := profile_id == "konkan"
	# Source paint / dash materials are local, but still use temporary overrides:
	# switching back never alters the Kaveri or the interactive lamp materials.
	var paint := _material("206764" if crossover else ("80334d" if sport else "74734f"), 0.38)
	var roof := _material("202a30" if crossover else ("332b3b" if sport else "b6aa87"), 0.61)
	var dash := _material("303a40" if crossover else ("322d38" if sport else "4d4a3f"), 0.88)
	var mapping := {"cb4c26":paint, "d84522":paint, "ea6031":roof, "22292c":dash}
	_tint(body, mapping)
	if not _coachwork.has(profile_id):
		_coachwork[profile_id] = _build(crossover, sport)
	var accent := MeshInstance3D.new()
	accent.name = TRIM_NAME
	accent.mesh = _coachwork[profile_id]
	body.add_child(accent)

static func _restore(parent: Node) -> void:
	for child in parent.get_children():
		if child is MeshInstance3D and child.has_meta(ORIGINAL):
			# A null original is recorded as false (set_meta(null) removes the key).
			var previous = child.get_meta(ORIGINAL)
			child.material_override = previous if previous is Material else null
			child.remove_meta(ORIGINAL)
		if child is Node3D and not (child is Camera3D or child is SubViewport):
			_restore(child)

static func _tint(parent: Node, mapping: Dictionary) -> void:
	for child in parent.get_children():
		if child is MeshInstance3D and child.mesh is PrimitiveMesh:
			var base = child.mesh.material
			if base is StandardMaterial3D:
				var match_color := (base as StandardMaterial3D).albedo_color.to_html(false)
				if mapping.has(match_color):
					child.set_meta(ORIGINAL, child.material_override if child.material_override != null else false)
					child.material_override = mapping[match_color]
		if child is Node3D and not (child is Camera3D or child is SubViewport):
			_tint(child, mapping)

static func _material(hex: String, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = rough
	return mat

# Bake the individual pieces into a single indexed mesh with one draw per
# material slot rather than a scene node and a draw for each slat or roof foot.
static func _build(crossover: bool, sport: bool) -> ArrayMesh:
	var steel := _brush(_material("323b40" if crossover else "393c36", 0.72))
	var alloy := _brush(_material("b6bdb8" if crossover else "a7a59a", 0.42))
	var trim := _brush(_material("bd8963" if crossover else ("e5a14e" if sport else "c6ad7b"), 0.66))
	var rubber := _brush(_material("222729", 0.94))
	if crossover:
		# Sleek parallel roof blades slope down into recessed mounts.
		for side in [-1, 1]:
			var x: float = side * 0.63
			_rod(alloy, Vector3(x, 1.52, -1.88), Vector3(x, 1.595, -1.57), 0.045, 0.042)
			_rod(alloy, Vector3(x, 1.595, -1.57), Vector3(x, 1.595, 0.25), 0.045, 0.042)
			_rod(alloy, Vector3(x, 1.595, 0.25), Vector3(x, 1.52, 0.45), 0.045, 0.042)
			# Fixed rear quarter only; the functioning front door stays clear.
			_box(steel, Vector3(side*0.828, 0.42, 0.03), Vector3(0.032, 0.11, 1.42))
			_box(trim, Vector3(side*0.848, 0.464, 0.04), Vector3(0.012, 0.018, 1.20))
		_box(steel, Vector3(0.0, 0.48, -2.855), Vector3(1.10, 0.21, 0.032))
		_box(alloy, Vector3(0.0, 0.44, -2.879), Vector3(0.86, 0.023, 0.015))
		# Airy horizontal dashboard, asymmetric bronze trim and slim central screen.
		_box(trim, Vector3(-0.29, 0.924, -1.845), Vector3(0.85, 0.022, 0.018))
		_box(steel, Vector3(-0.10, 1.008, -2.044), Vector3(0.32, 0.15, 0.035))
		_box(rubber, Vector3(-0.10, 1.008, -2.021), Vector3(0.29, 0.125, 0.012))
	elif sport:
		# Konkan keeps the open hatch roofline: rear lip, underslung chin and
		# short contrasting side blades rather than a roof load or spare.
		for side in [-1, 1]:
			_box(steel, Vector3(side*0.46, 1.51, 0.50), Vector3(0.095, 0.10, 0.16))
			_box(trim, Vector3(side*0.831, 0.41, 0.29), Vector3(0.024, 0.045, 0.81))
		_box(steel, Vector3(0, 1.56, 0.57), Vector3(1.49, 0.044, 0.22))
		_box(trim, Vector3(0, 1.564, 0.68), Vector3(1.41, 0.015, 0.013))
		_box(steel, Vector3(0, 0.365, -2.84), Vector3(1.56, 0.065, 0.11))
		_box(alloy, Vector3(0, 0.353, -2.897), Vector3(0.74, 0.018, 0.012))
		_box(steel, Vector3(0, 0.52, -2.851), Vector3(0.97, 0.19, 0.028))
		# Driver-side instrument cowl under the existing right-hand steering
		# wheel; physical vent divider and a single accent line on the fascia.
		_box(steel, Vector3(0.34, 0.99, -2.06), Vector3(0.40, 0.074, 0.17))
		_box(rubber, Vector3(-0.10, 0.89, -1.845), Vector3(0.23, 0.08, 0.022))
		_box(alloy, Vector3(-0.10, 0.89, -1.83), Vector3(0.01, 0.066, 0.013))
		_box(trim, Vector3(-0.39, 0.933, -1.85), Vector3(0.65, 0.017, 0.02))
	else:
		# Raised utility roof basket, sparse bars; no extra shadow-casting lights.
		for side in [-1, 1]:
			var x: float = side * 0.62
			for z in [-1.55, 0.24]:
				_box(steel, Vector3(x, 1.548, z), Vector3(0.09, 0.095, 0.17))
			_box(steel, Vector3(x, 1.64, -0.65), Vector3(0.048, 0.065, 2.09))
			_box(steel, Vector3(side*0.842, 0.255, -1.18), Vector3(0.08, 0.07, 1.55))
		for z in [-1.67, -1.0, -0.30, 0.37]:
			_box(steel, Vector3(0, 1.618, z), Vector3(1.27, 0.042, 0.050))
		# A stowed rear spare, offset away from the rear plate and lamp banks.
		_disc(rubber, Vector3(-0.28, 1.018, 0.855), 0.286, 0.17, 18)
		_disc(steel, Vector3(-0.28, 1.018, 0.946), 0.183, 0.027, 16)
		_disc(alloy, Vector3(-0.28, 1.018, 0.966), 0.077, 0.018, 10)
		_box(steel, Vector3(0.0, 0.58, -2.857), Vector3(1.25, 0.24, 0.03))
		for x in [-0.37, -0.185, 0.0, 0.185, 0.37]:
			_box(alloy, Vector3(x, 0.58, -2.881), Vector3(0.026, 0.15, 0.015))
		_box(alloy, Vector3(0, 0.384, -2.846), Vector3(0.88, 0.105, 0.045))
		# Two analogue instrument pods and the passenger grab handle, not false UI.
		for x in [0.23, 0.44]:
			_disc(steel, Vector3(x, 0.97, -2.064), 0.092, 0.115, 16)
			_disc(rubber, Vector3(x, 0.97, -2.001), 0.079, 0.014, 16)
		for x in [-0.55, -0.24]:
			_box(steel, Vector3(x, 0.916, -1.825), Vector3(0.03, 0.035, 0.085))
		_box(trim, Vector3(-0.395, 0.916, -1.778), Vector3(0.34, 0.035, 0.035))
	var mesh := ArrayMesh.new()
	for st in [steel, alloy, trim, rubber]:
		st.index()
		st.commit(mesh)
	return mesh

static func _brush(mat: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st

static func _box(st: SurfaceTool, p: Vector3, size: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	st.append_from(mesh, 0, Transform3D(Basis.IDENTITY, p))

static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, width: float, height: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, a.distance_to(b))
	st.append_from(mesh, 0, Transform3D(Basis.looking_at(b - a, Vector3.UP), 0.5*(a+b)))

static func _disc(st: SurfaceTool, center: Vector3, radius: float, depth: float, sides: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = sides
	mesh.rings = 0
	st.append_from(mesh, 0, Transform3D(Basis(Vector3.RIGHT, PI*0.5), center))
