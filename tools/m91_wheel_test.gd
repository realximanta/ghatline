extends SceneTree
# Footprint, corner normals, front-face winding, cavities, opacity and caching
# on all four models, both left/right. Run from repository root:
# godot --headless --path game -s ../tools/m91_wheel_test.gd
const Wheel := preload("res://m91_wheel_mesh.gd")
const Fleet := preload("res://m9_vehicles.gd")
var errors: Array[String] = []
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		printerr(message)

func _init() -> void:
	var designs := {}
	for id in Fleet.IDS:
		var rad := float(Fleet.profile(id)["radius"])
		var width := Wheel.width_for(id)
		for side in [-1,1]:
			var mesh := Wheel.mesh_for(id,rad,width,side)
			var label := "%s wheel %d: " % [id,side]
			check(mesh == Wheel.mesh_for(id,rad,width,side),label+"resources shared between axles")
			check(mesh.get_surface_count()==3,label+"three surfaces without extra draws for spoke geometry")
			var bounds := mesh.get_aabb()
			check(bounds.get_center().length()<0.00002,label+"centered on original axle")
			check(abs(bounds.size.x-2.0*rad)<0.00002 and abs(bounds.size.z-2.0*rad)<0.00002,label+"vertical and longitudinal radii equal physics spec")
			check(abs(bounds.size.y-width)<0.00002,label+"correct section width")
			var triangles := 0
			var solid := true
			var winding := true
			var norms := true
			var far_face := -100.0
			var far_rotor := -100.0
			for k in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(k)
				var mat: StandardMaterial3D = mesh.surface_get_material(k)
				solid = solid and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
				var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				triangles += floori(indices.size()/3.0)
				for j in pos.size():
					if not pos[j].is_finite() or absf(normals[j].length()-1.0) > 0.002:
						norms = false
					var polar_r := Vector2(pos[j].x,pos[j].z).length()
					if k == 1 and polar_r/rad > 0.40:
						far_face = maxf(far_face,-side*pos[j].y)
					if k == 2 and polar_r/rad > 0.30 and polar_r/rad<0.64:
						if abs(-side*pos[j].y-width*0.5*0.245)<0.00002:
							far_rotor = maxf(far_rotor,-side*pos[j].y)
				for j in range(0,indices.size(),3):
					var a := indices[j]
					var b := indices[j+1]
					var c := indices[j+2]
					var normal := (pos[b]-pos[a]).cross(pos[c]-pos[a]).normalized()
					if normal.length_squared()<0.9 or normal.dot(normals[a]+normals[b]+normals[c])>=-0.01:
						winding = false
			check(norms and winding,label+"finite unit normals, non-degenerate clockwise triangles")
			check(solid,label+"opaque low-cost materials")
			check(far_rotor>0 and far_face-far_rotor>width*0.18,label+"face points outward; rotor sits behind the spokes")
			check(triangles>1000 and triangles<=2600,label+"geometry budget")
			if side == -1:
				designs[triangles] = true
				print(id," ",triangles," triangles per wheel")
	check(designs.size()==4,"distinct geometry for every rim style")
	print("M91_WHEELS ",checks," checks; ",errors.size()," failures")
	quit(0 if errors.is_empty() else 1)
