extends SceneTree
# Render geometry checks in body coordinates, independent of a GPU/display.
const Hatch = preload("res://m91_hatch_shells.gd")
const Fleet = preload("res://m9_vehicles.gd")
var cases := 0
var failures := 0

func check(value: bool, label: String) -> void:
	cases += 1
	if not value:
		failures += 1
		push_error(label)

func first_hit(mesh: ArrayMesh, pos: Vector3, dir: Vector3, offset := Vector3.ZERO) -> float:
	var face := mesh.get_faces()
	var best := INF
	for j in range(0,face.size(),3):
		var a:=face[j]+offset
		var b:=face[j+1]+offset
		var c:=face[j+2]+offset
		var result = Geometry3D.ray_intersects_triangle(pos,dir,a,b,c)
		if result != null:
			best=minf(best,pos.distance_to(result))
	return best

func _initialize() -> void:
	for id in ["kaveri","konkan"]:
		var shell := Hatch.build(id)
		var skin := Hatch.build_door(id)
		var copy := Hatch.build(id)
		var opaque := shell.get_node("PressedBody").mesh as ArrayMesh
		var glass := shell.get_node("FixedGlazing").mesh as ArrayMesh
		var door := skin.get_node("DoorShell").mesh as ArrayMesh
		var pane := Hatch.window_mesh(id)
		check(opaque == copy.get_node("PressedBody").mesh,id+" reuses the same geometry")
		check(shell.get_node("FixedGlazing").cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,id+" transparent glazing doesn't cast a black shadow")
		var tri_count := 0
		var valid := true
		for mesh in [opaque,glass,door,pane]:
			for i in mesh.get_surface_count():
				var arrays: Array=mesh.surface_get_arrays(i)
				var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				var faces: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				valid=valid and faces.size()%3==0 and verts.size()==normals.size() and mesh.surface_get_material(i)!=null
				for j in verts.size():
					valid=valid and verts[j].is_finite() and absf(normals[j].length_squared()-1.0)<0.003
				for j in range(0,faces.size(),3):
					var a:=verts[faces[j]]
					var b:=verts[faces[j+1]]
					var c:=verts[faces[j+2]]
					valid=valid and (b-a).cross(c-a).length_squared()>1e-15
				tri_count+=faces.size()/3
		check(valid,id+" finite indexed surfaces, nondegenerate triangles and unit normals")
		check(tri_count>1000 and tri_count<4100,id+" bounded exterior detail")
		var profile: Dictionary = Fleet.profile(id)
		var metres: float = opaque.get_aabb().size.z*float(profile.wheelbase)/2.4
		check(absf(metres-float(profile.length))<0.002,id+" dimensions match the M9 bumper-to-bumper length")
		for z in [-2.4,0.0]:
			var ray := Vector3(1.10,0.54,z)
			check(first_hit(opaque,ray,Vector3.LEFT)>0.43,id+" open arch clears tyre at station "+str(z))
		for y in [0.64,1.17]:
			var from := Vector3(1.1,y,-1.15)
			check(first_hit(opaque,from,Vector3.LEFT)>0.8 and first_hit(glass,from,Vector3.LEFT)>0.8,id+" open driver's doorway not blocked at "+str(y))
			var test_mesh: ArrayMesh = pane if y>1.0 else door
			var off: Vector3 = Hatch.PIVOT + Hatch.PANE if y>1.0 else Hatch.PIVOT
			check(first_hit(test_mesh,from,Vector3.LEFT,off)<0.6,id+" closed articulated door or window covers its aperture")
		var window_ray := Vector3(1.10,1.24,-1.13)
		check(first_hit(pane,window_ray,Vector3.LEFT,Hatch.PIVOT+Hatch.PANE-Vector3.UP*0.54)>0.8,id+" lowered glass clears side view")
		for x in [0.34,0.47,0.58,0.73]:
			var origin:=Vector3(x,0.65,-4.0)
			check(first_hit(opaque,origin,Vector3.BACK)>1.119,id+" live headlamp or signal not buried at x "+str(x))
		shell.free()
		skin.free()
		copy.free()
		print(id," hatch exterior triangles=",tri_count," declared length=",profile.length," built length=",metres)
	print("M91_HATCH ",cases," checks; ",failures," failures")
	quit(1 if failures else 0)
