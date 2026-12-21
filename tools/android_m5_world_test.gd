extends SceneTree
## Exercise actual streamed scenery and hard mobile budgets. Stock M3/M4 suites
## separately verify lane/obstacle equality and the pre-existing camera route.
const W := preload("res://android_m4_world.gd")
const C := preload("res://cell.gd")
const A := preload("res://alps.gd")
var failures := 0
var checks := 0
func ck(ok:bool, msg:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)

func _initialize() -> void: call_deferred("run")
func _needle_guard() -> void:
	var common := StandardMaterial3D.new()
	var mesh := W._crown(common)
	var mat := mesh.surface_get_material(0) as StandardMaterial3D
	ck(mesh.get_surface_count()==1 and mesh.get_faces().size()==96*3,"fir triangle/batch budget changed")
	ck(common.albedo_texture==null and common.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,
		"fir art leaked into the common props material")
	ck(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and mat.alpha_scissor_threshold>0.0,
		"needle fringe must use an alpha cutout, not blended surfaces")
	var pixels := mat.albedo_texture.get_image()
	ck(pixels.get_size()==Vector2i(128,64) and pixels.has_mipmaps(),"compact mipmapped foliage expected")
	var visible := 0
	var hidden := 0
	var min_tone := 1.0
	var max_tone := 0.0
	for y in pixels.get_height():
		for x in pixels.get_width():
			var c := pixels.get_pixel(x,y)
			if c.a>=mat.alpha_scissor_threshold:
				visible+=1
				min_tone=minf(min_tone,c.get_luminance())
				max_tone=maxf(max_tone,c.get_luminance())
			else:
				hidden+=1
	ck(visible>2100 and hidden>2100 and max_tone-min_tone>0.17,
		"needles must have both color detail and substantial silhouette gaps")
	var surface := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var texcoords: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
	ck(normals[0].dot(normals[1])<0.98 and texcoords[0].distance_to(texcoords[1])>0.25,
		"sprays need smooth shading and valid texture coordinates")
	ck(W._crown(common).surface_get_material(0).albedo_texture==mat.albedo_texture,
		"rebuilding scenery must reuse the same foliage texture")

func run() -> void:
	_needle_guard()
	var peak_triangles := 0
	var cut_faces := 0
	var foliage_faces := 0
	for region in ["val_sera", "lago_bruma", "col_vetro"]:
		A.set_region(region)
		for id in [0,1,2,4,5,6,8,13,42,59]:
			var data := C.new()
			data.mobile_alpine_relief=true
			var example_trees := [
				[Transform3D(Basis.IDENTITY,Vector3(1,1,1)),Color.WHITE],
				[Transform3D(Basis.IDENTITY,Vector3(2,2,2)),Color.WHITE],
				[Transform3D(Basis.IDENTITY,Vector3(3,3,3)),Color.WHITE]]
			data.pines=example_trees.duplicate(true)
			W.dress_cell(data,id)
			ck(data.pines.size()==example_trees.size() and data.boxes.is_empty() and data.solids.is_empty(),"decorator changed gameplay instances")
			ck(data.pines[0][0].origin==Vector3(1,1,1) and data.pines[2][0].origin==Vector3(3,3,3),"tree root moved")
			ck(data.pines[0][0].basis!=data.pines[1][0].basis and data.pines[0][1]!=data.pines[2][1],"duplicate cambium/tint")
			ck(data.verts.size()<=320*3 and data.verts.size()%3==0,"mobile dressing triangle budget exceeded")
			peak_triangles=maxi(peak_triangles,data.verts.size()/3)
			var outside := true
			for i in data.verts.size():
				var p: Vector3 = data.verts[i]
				var s := A.station(p)
				var x := A.offset_at(p,s)
				if not p.is_finite() or not data.normals[i].is_finite() or (x> -29.0 and x<29.0+A.spur(s)):
					outside = false
				if data.material_kinds[i].x==4.0: cut_faces+=1
				else: foliage_faces+=1
			ck(outside,"scenery entered driving envelope at "+region+" "+str(id))
			var repeat := C.new()
			repeat.mobile_alpine_relief=true
			repeat.pines=example_trees.duplicate(true)
			W.dress_cell(repeat,id)
			ck(repeat.pines==data.pines and repeat.verts==data.verts and repeat.colors==data.colors,"cell changed after rebuild")
	A.set_region("val_sera")
	ck(cut_faces>0 and foliage_faces>0,"both bedrock and willow silhouettes must appear")
	print("GHATLINE_ANDROID_M5_WORLD_OK %d checks; %d failures, max sampled extra %d triangles/cell."%[checks,failures,peak_triangles])
	quit(1 if failures else 0)
