extends SceneTree
## Checks the same materials, equipment lamp instances and switches used by
## pass.tscn, without claiming a hardware frame rate or visual signoff.
const Finish := preload("res://m91_vehicle_finish.gd")
const Equipment := preload("res://equipment.gd")
const Dynamics := preload("res://dynamics.gd")

var checks := 0
var failed := 0

func ck(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("M9.1 FINISH " + label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var paints := {}
	for id: String in Finish.IDS:
		var paint := Finish.mat(&"paint",id)
		var dash := Finish.mat(&"dash",id)
		var seat := Finish.mat(&"seat",id)
		for role in Finish.ROLES:
			var m := Finish.mat(role,id)
			ck(m == Finish.mat(role,id) and m.next_pass == null and m.albedo_texture == null,
				id + "/" + String(role) + " uses one cached standard material, no textures/next pass")
			if role in [&"glass",&"glass_rear"]:
				ck(m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and
					m.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED and
					m.cull_mode == BaseMaterial3D.CULL_DISABLED and m.albedo_color.a > .05 and m.albedo_color.a <= .30,
					id + "/" + String(role) + " clear on inside and outside")
			else:
				ck(m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, id + "/" + String(role) + " opaque")
		ck(not paints.has(paint.albedo_color),id+" recognizable paint color")
		paints[paint.albedo_color]=true
		ck(paint.roughness < dash.roughness and dash.roughness < seat.roughness,id+" three distinct surface responses")
	ck(Finish.mat(&"brushed","kaveri") == Finish.mat(&"brushed","satpura"),"shared metal doesn't allocate by car")
	ck(Finish.mat(&"glass").albedo_color.a < Finish.mat(&"glass_rear").albedo_color.a,"front glass clearer than privacy glass")
	var kit := Equipment.new()
	root.add_child(kit)
	var live_materials: Array = kit.lamps.duplicate()+kit.indicators.duplicate()
	var original_pos := {}
	for q in kit.get_children():
		var n := q as MeshInstance3D
		if n and live_materials.has(n.mesh.material):
			original_pos[n.mesh.material] = n.position
	ck(original_pos.size()==8,"captured all original lit lenses")
	ck(Finish.fit_optics(kit)==8,"replaced exactly eight lenses")
	ck(Finish.fit_optics(kit)==0,"second install does not duplicate fixtures")
	var seen := {}
	for q in kit.get_children():
		var n := q as MeshInstance3D
		if not n or not n.has_meta(&"m91_optics"):
			continue
		var m := n.get_active_material(0) as StandardMaterial3D
		ck(live_materials.has(m) and not seen.has(m) and n.position==original_pos[m],
			"geometry reuses the original movable switch material and mount")
		seen[m]=true
		var mesh := n.mesh
		ck(mesh is ArrayMesh and mesh.get_surface_count() == 3 and mesh.get_faces().size()/3==63 and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"each lamp has static gasket and reflector, 63 total triangles")
		var bounds := mesh.get_aabb()
		ck(bounds.size.z < .03 and bounds.size.y <= .105 and bounds.size.x <= .381,
			"lens remains within physical light unit")
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var good := true
			for k in range(0,indices.size(),3):
				var a := indices[k]
				var b := indices[k+1]
				var c := indices[k+2]
				var face_n := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
				if face_n.length_squared() < 1e-15 or face_n.normalized().dot(normals[a])>-.98:
					good=false
			ck(good,"nondegenerate clockwise faces and outward normals")
	ck(seen.size()==8,"all four signal + four main/rear materials remain separate")
	var sim := Dynamics.new()
	kit.update(0.0,sim,0.0,false)
	var off: Color = kit.lamps[0].albedo_color
	var dark_signal: Color = kit.indicators[0].albedo_color
	kit.command(KEY_L,sim)
	kit.update(.01,sim,1.0,false)
	ck(kit.lamps[0].albedo_color != off and kit.beam.visible,"low beam updates rendered material and real beam")
	ck(kit.lamps[1].albedo_color == Color("ff2712"),"brake illuminates live rear lens")
	kit.signal_dir=-1
	kit.update(.01,sim,0.0,false)
	ck(kit.indicators[0].albedo_color!=dark_signal and kit.indicators[2].albedo_color==dark_signal,
		"left signal flashes independently of right")
	kit.command(KEY_L,sim)
	kit.update(.01,sim,0.0,false)
	ck(kit.beam.spot_range == 56, "high beam still operates")
	kit.free()
	print("M9.1 finish: ", checks-failed,"/",checks)
	if failed==0:
		print("GHATLINE_M91_FINISH_PASS")
	quit(1 if failed else 0)
