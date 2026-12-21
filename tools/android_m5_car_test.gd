extends SceneTree
## Real Android entry, not a standalone posed mesh. Existing M4 acceptance tests
## cover gauges, brake switch, ground shade and camera. Here guard the new die,
## hinge/pane continuity and restoration of native lights after garage swaps.
const Art = preload("res://android_m4_car.gd")
const Hatch = preload("res://m91_hatch_shells.gd")
const Garage = preload("res://android_m4_garage.gd")
var checks := 0
var bad := 0

func ck(v: bool, why: String) -> void:
	checks += 1
	if not v:
		push_error(why)
		bad += 1

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	road.set_physics_process(false)
	var native := Hatch.build("kaveri")
	var native_door := Hatch.build_door("kaveri")
	var pairs: Array = [
		[road.m91_exterior.get_node("PressedBody").mesh,native.get_node("PressedBody").mesh,Vector3.ZERO],
		[road.m91_exterior.get_node("FixedGlazing").mesh,native.get_node("FixedGlazing").mesh,Vector3.ZERO],
		[road.m91_door_skin.get_node("DoorShell").mesh,native_door.get_node("DoorShell").mesh,Hatch.PIVOT],
		[road.glass.mesh,Hatch.window_mesh("kaveri"),Hatch.PIVOT+Hatch.PANE]]
	for pair in pairs:
		var geo: ArrayMesh = pair[0]
		var original: ArrayMesh = pair[1]
		ck(geo != original and geo.get_surface_count() == original.get_surface_count(),"mobile copy only; same number of draw surfaces")
		var angle_error := 0.0
		var max_error := 0.0
		var changed := 0
		var sane := true
		for i in geo.get_surface_count():
			var a := geo.surface_get_arrays(i)
			var b := original.surface_get_arrays(i)
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var src: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
			var norm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			ck(pts.size() == src.size(),"stable topology")
			ck(geo.surface_get_material(i) == original.surface_get_material(i),"original registered materials available")
			for j in pts.size():
				var target := Art._form(src[j]+Vector3(pair[2]))-Vector3(pair[2])
				sane = sane and pts[j].is_finite() and norm[j].is_finite()
				max_error = maxf(max_error,pts[j].distance_to(target))
				angle_error = maxf(angle_error,absf(norm[j].length()-1.0))
				if pts[j].distance_to(src[j]) > .018: changed += 1
		var threshold := 10 if geo.resource_name.ends_with("SlidingGlass") else 60
		print(geo.resource_name," formed vertices: ",changed)
		ck(changed >= threshold and max_error < .003 and angle_error < .002 and sane,"pressed surface follows body space with valid normals")
	var cap := Hatch._roof(false,1.0,.98)
	var sculpt := Art._form(cap)
	ck(sculpt.z < cap.z-.10 and sculpt.x < cap.x-.045,"rear glass rakes forwards and roof narrows")
	for z in [0.,-2.4]:
		var axle := Vector3(.735,.32,z)
		ck(Art._form(axle).distance_to(axle)<.001, "axle datum unchanged")
	var before: Array = []
	for n in road.kit.get_children():
		if n is MeshInstance3D and n.has_meta(&"m91_optics") and n.position.z > 0:
			before.append([n,n.transform])
			ck(n.scale.y < .6,"slim rear lamp follows body")
	ck(before.size() == 4,"both indicator and position optics")
	Garage.choose_vehicle(road,"satpura")
	for pair in before: ck(pair[0].scale.is_equal_approx(Vector3.ONE),"shared electrical node restored on garage swap")
	Garage.choose_vehicle(road,"kaveri")
	for pair in before: ck(pair[0].transform.is_equal_approx(pair[1]),"installing twice does not compound lamp pose")
	native.free()
	native_door.free()
	road.free()
	print("GHATLINE_ANDROID_M5_CAR %d checks; %d failures" % [checks,bad])
	quit(0 if bad==0 else 1)
