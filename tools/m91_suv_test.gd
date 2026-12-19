extends SceneTree
## Original SUV panel geometry contract. No display or external assets needed.
const SUV := preload("res://m91_suv_shells.gd")
const Cars := preload("res://m9_vehicles.gd")
var checks := 0
var failed := 0

func check(ok: bool,why: String) -> void:
	checks += 1
	if not ok:
		failed+=1
		printerr("M91_SUV FAIL: ",why)

func _init() -> void:
	var unknown := SUV.build("unknown")
	check(unknown.get_child_count()==0,"unknown id yields no substitute vehicle")
	unknown.free()
	for id: String in ["nilgiri","satpura"]:
		var shell := SUV.build(id)
		var copy := SUV.build(id)
		var p := Cars.profile(id)
		check(shell.get_child_count()==3,id+" split fixed, hinged and sliding meshes")
		var fixed := shell.get_node("FixedShell") as MeshInstance3D
		var skin := shell.get_node("DoorSkin") as MeshInstance3D
		var pane := shell.get_node("DoorPane") as MeshInstance3D
		var box := fixed.mesh.get_aabb()
		check(absf(box.size.z * float(p.wheelbase)/2.4 - float(p.length)) < 0.006,id+" shell length matches vehicle profile, axle stretch retained")
		check(absf(box.end.y * float(p.body_height)/1.54 - float(p.body_height)) < 0.016,id+" fitted roof/rails at nominal body height")
		check(skin.mesh.get_aabb().position.x>0.68 and pane.mesh.get_aabb().position.x>0.63,id+" right-hand moving skin/glass isolated")
		check(pane.mesh.get_surface_count()==1 and pane.mesh.surface_get_name(0)=="glass",id+" single driver pane")
		var triangles := 0
		var clean := true
		var correct_normals := true
		var cache_ok := true
		for mi: MeshInstance3D in shell.get_children():
			cache_ok = cache_ok and (copy.get_node(NodePath(mi.name)) as MeshInstance3D).mesh == mi.mesh
			for i in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(i)
				var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				triangles += int(indices.size()/3.0)
				for j in range(0,indices.size(),3):
					var v := positions[indices[j]]
					var clockwise := (positions[indices[j+2]]-v).cross(positions[indices[j+1]]-v)
					clean = clean and v.is_finite() and clockwise.length_squared()>1e-12
					correct_normals = correct_normals and clockwise.dot(normals[indices[j]])>0
		check(cache_ok,id+" reselection shares immutable GPU meshes")
		check(clean,id+" finite vertices without degenerate triangles")
		check(correct_normals,id+" clockwise front faces agree with shading normals")
		check(triangles>1000 and triangles<=3200,id+" all external panels stay within 3200 triangles")
		print("M91_SUV ",id," ",triangles," exterior triangles")
		shell.free()
		copy.free()
	print("M91_SUV ",checks," checks; ",failed," failures")
	quit(0 if failed==0 else 1)
