extends SceneTree
## Production garage selection: instance-only finishes, original geometry and
## working hardware. Do not count a static material preview as a driving test.
const Garage = preload("res://android_m4_garage.gd")
const Finish = preload("res://m91_vehicle_finish.gd")
var checks := 0
var errors := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func run() -> void:
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	road.set_physics_process(false)
	var cache := {}
	for id: String in ["nilgiri","satpura","konkan","nilgiri","satpura","konkan"]:
		Garage.choose_vehicle(road,id)
		check(road.selected_vehicle == id and road.sim.vehicle_id == id, id+": selected through garage")
		var panels: Array = road.m91_exterior.find_children("*","MeshInstance3D",true,false)
		if road.m91_door_skin is MeshInstance3D: panels.append(road.m91_door_skin)
		else: panels.append_array(road.m91_door_skin.find_children("*","MeshInstance3D",true,false))
		var count := {"paint":0,"roof":0,"glass_rear":0}
		for p: MeshInstance3D in panels:
			var mesh := p.mesh as ArrayMesh
			if not mesh: continue
			for idx in mesh.get_surface_count():
				var role := mesh.surface_get_name(idx)
				var override := p.get_surface_override_material(idx)
				if not count.has(role):
					check(override==null,id+": not replacing "+role)
					continue
				count[role] += 1
				var source := mesh.surface_get_material(idx) as StandardMaterial3D
				check(override!=null and source==Finish.mat(role,id),id+": only on instance "+role)
				if not override: continue
				var key := id+"/"+role
				check(override.resource_name=="M5/Fleet/"+key and (not cache.has(key) or cache[key]==override),id+": cached "+role)
				cache[key]=override
				if role=="paint":
					check(override is ShaderMaterial and override.get_shader_parameter("pigment")==source.albedo_color,id+": original paint identity")
				elif role=="glass_rear":
					var tint := override as StandardMaterial3D
					check(tint.transparency==source.transparency and tint.albedo_color.a<.5 and tint.albedo_color.a>source.albedo_color.a,id+": readable rear glazing")
		check(count.paint>=2 and count.roof>=1 and count.glass_rear>=1,id+": body/door and glazing treated")
		check(road.brake_lamps.size()>0 and is_instance_valid(road.door) and is_instance_valid(road.glass),id+": electrical and door nodes retained")
	Garage.choose_vehicle(road,"kaveri")
	check(road.m91_exterior.has_node("RallyFinish") and road.glass.mesh.resource_name.ends_with("SlidingGlass"),"Kaveri returns to its own body fit")
	road.free()
	print("GHATLINE_ANDROID_M5_FLEET %d checks; %d failures" % [checks,errors])
	quit(0 if errors==0 else 1)
