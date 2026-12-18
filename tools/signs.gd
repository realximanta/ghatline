extends SceneTree
const Signs = preload("res://road_signs.gd")
const Alps = preload("res://alps.gd")
var failures := 0
var checks := 0

func expect(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var signs := Signs.new()
	root.add_child(signs)
	var anchors := []
	for kind in ["signal_main","signal_main","signal_side","stop","yield","junction","priority"]:
		anchors.append({"kind":kind,"station":100.0,"lateral":7.0,"direction":Vector3.FORWARD})
	var speeds := [{"station":301.0,"direction":1,"limit":30},{"station":901.0,"direction":-1,"limit":50},{"station":1001.0,"direction":1,"limit":30},{"station":1500.0,"direction":1,"limit":110}]
	signs.configure(anchors,speeds)
	expect(signs.get_child_count()==11,"one mesh per sign and signal")
	var valid := true
	for post in signs.get_children():
		valid = valid and post is MeshInstance3D and post.mesh!=null and post.mesh.get_surface_count()==1
		valid = valid and post.visibility_range_end>0 and post.transform.basis.is_orthonormal()
		var mesh: ArrayMesh = post.mesh
		valid = valid and mesh.get_aabb().size.y>2.0 and mesh.surface_get_array_len(0)>36
	expect(valid,"bounded geometry is present without textures or external fonts")
	expect(signs.get_child(0).mesh==signs.get_child(1).mesh,"equal signal heads share a mesh")
	expect(signs.get_child(7).mesh==signs.get_child(9).mesh,"equal speed signs share geometry")
	expect(signs.get_child(7).mesh!=signs.get_child(8).mesh,"different limits have distinct faces")
	var up: MeshInstance3D = signs.get_child(7)
	var down: MeshInstance3D = signs.get_child(8)
	for pair in [[up,301.0,1],[down,901.0,-1]]:
		var post: Node3D=pair[0]
		var st: float=pair[1]
		var direction: int=pair[2]
		var toward_sign := Vector3.FORWARD.rotated(Vector3.UP,Alps.heading(st))*direction
		expect((-post.transform.basis.z).dot(toward_sign)>0.999,"sign faces the approaching driver")
		expect(Alps.offset_at(post.position,st)*direction>4.6,"sign stands outside the driving lane")
	var old: Mesh = signs.get_child(0).mesh
	signs.update_signals("green","red")
	expect(signs.get_child(0).mesh!=old and signs.get_child(2).mesh==old,"main and side signals change independently")
	var green: Mesh = signs.get_child(0).mesh
	signs.update_signals("green","red")
	expect(signs.get_child(0).mesh==green,"unchanged phase reuses exact mesh")
	signs.update_signals("amber","green")
	expect(signs.get_child(0).mesh!=green and signs.get_child(2).mesh==green,"amber is a distinct aspect")
	signs.update_signals("invalid","amber")
	expect(signs.get_child(0).mesh==old,"invalid phase fails red")
	signs.configure([],[])
	expect(signs.get_child_count()==0,"repeat setup removes old posts")
	signs.free()
	print("%d sign checks, %d failure(s)" % [checks,failures])
	quit(1 if failures else 0)
