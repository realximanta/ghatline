extends SceneTree
## Tests actual generated mesh data rather than constants or screenshots alone.
const A := preload("res://alps.gd")
const Cell := preload("res://cell.gd")
const S := preload("res://stream.gd")
const W3 := preload("res://android_m3_world.gd")
const W4 := preload("res://android_m4_world.gd")
var failures := PackedStringArray()
var total := 0

func check(ok: bool, message: String) -> void:
	total+=1
	if not ok: failures.append(message)

func _initialize() -> void: call_deferred("run")
func run() -> void:
	A.set_region("val_sera")
	var stream := S.new()
	W3.attach(stream)
	check(not stream.mobile_alpine_relief, "legacy stage not implicitly promoted")
	W4.attach(stream)
	check(stream.mobile_alpine_relief and stream.ground_material.get_shader_parameter("m4_alpine"),"M4 material bound")
	check(stream.crown.get_faces().size()==96*3 and stream.crown.get_surface_count()==1,"single opaque 96-triangle spruce")
	for key in ["m4_rock","m4_asphalt"]:
		var tex: Texture2D = stream.ground_material.get_shader_parameter(key)
		check(tex!=null and tex.get_size()==Vector2(512,512), "512² photographic asset: "+key)
	# Demonstrate asymmetric terrain actual heights and a continuous loop.
	var shape := Cell.new()
	shape.mobile_alpine_relief=true
	check(shape.ground(100., 1, 3).y - shape.ground(100., -1, 3).y > 35.,"different valley and cliff silhouette above the first village")
	check(shape.ground(0.,1,5).distance_to(shape.ground(12000.,1,5))<0.02,"no mesh seam at loop closure")
	for id in [0,1,5,8,13,42,53,59]:
		var pre := Cell.new()
		var post := Cell.new()
		pre.build(id,true,false)
		post.build(id,true,true)
		var label := " at cell "+str(id)
		check(pre.solids==post.solids and pre.boxes==post.boxes,"physical obstacles and authored props unchanged"+label)
		check(post.verts.size()<=pre.verts.size() and post.pines.size()==pre.pines.size(),"no extra cell vertices or instances"+label)
		for side in [-1,1]:
			var station := float(id)*200.+50.
			check(pre.ground(station,side,0)==post.ground(station,side,0) and pre.ground(station,side,1)==post.ground(station,side,1),"driving envelope and foliage contacts preserved"+label)
		for k in range(0,post.verts.size(),59):
			if not post.verts[k].is_finite() or not post.normals[k].is_finite():
				failures.append("non-finite geometry"+label)
				break
	stream.load_at(0.,1,true)
	check(stream.active.size()==8, "entry stream installs eight M4 cells")
	var n: MeshInstance3D=stream.active[0][0]
	check(n.material_override==stream.ground_material and n.mesh.get_surface_count()==1,"one terrain surface per cell")
	stream.free()
	for issue in failures: push_error(issue)
	print("GHATLINE_ANDROID_M4_WORLD_OK %d checks, %d failures"%[total,failures.size()])
	quit(1 if not failures.is_empty() else 0)
