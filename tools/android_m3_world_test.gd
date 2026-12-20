extends SceneTree
const A = preload("res://alps.gd")
const C = preload("res://cell.gd")
const W = preload("res://android_m3_world.gd")
const S = preload("res://stream.gd")
var failures := PackedStringArray()
var checked := 0
func check(value: bool, label: String) -> void:
	checked += 1
	if not value: failures.append(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var stream := S.new()
	check(not stream.mobile_surface_detail, "desktop defaults unchanged")
	W.attach(stream)
	check(stream.mobile_surface_detail and bool(stream.ground_material.get_shader_parameter("mobile_surface_detail")), "material and stream opt-in agree")
	var crown_a := stream.crown.get_aabb()
	check(stream.crown.get_faces().size()==88*3 and stream.crown.get_surface_count()==1,"mobile spruce has 88 triangles in one opaque surface")
	check(is_equal_approx(crown_a.end.y,1.0) and crown_a.size.x>1.4,"crown retains full top and lateral silhouette")
	for region in ["val_sera","lago_bruma","col_vetro"]:
		A.set_region(region)
		for id in [0,1,4,6,8,13,29,59]:
			var desktop := C.new()
			var mobile := C.new()
			var repeat := C.new()
			desktop.build(id)
			mobile.build(id,true)
			repeat.build(id,true)
			var label := "%s:%d "%[region,id]
			var original := desktop.verts.size()
			var count := mobile.verts.size() - original
			check(mobile.solids == desktop.solids and mobile.boxes == desktop.boxes and mobile.pines == desktop.pines,label+"collision, sign, tree batches unchanged")
			check(mobile.verts.slice(0,original) == desktop.verts,label+"road and terrain positions unchanged")
			check(mobile.verts == repeat.verts and mobile.colors == repeat.colors,label+"deterministic")
			check(count >= 0 and count <= 2100 and count%3==0,label+"700-triangle added cell cap")
			check(mobile.verts.size()==mobile.normals.size() and mobile.colors.size()==mobile.verts.size() and mobile.material_kinds.size()==mobile.verts.size(),label+"attribute lengths")
			var paint := false
			var edge := false
			for uv in mobile.material_kinds:
				if is_equal_approx(uv.x,10.0): paint = true
				if is_equal_approx(uv.x,1.0) and absf(uv.y)>4.5: edge = true
				if paint and edge:break
			check(paint and edge,label+"road paint and shoulder metadata")
			if id==0: check(count>0,label+"entry cell visible treatment")
			for i in range(original,mobile.verts.size()):
				if not mobile.verts[i].is_finite() or not mobile.normals[i].is_finite():
					failures.append(label+"nonfinite verge triangle")
					break
	A.set_region("val_sera")
	stream.free()
	for msg in failures: push_error(msg)
	print("Android M3 scenery: %d checks, %d failures"%[checked,failures.size()])
	quit(1 if not failures.is_empty() else 0)
