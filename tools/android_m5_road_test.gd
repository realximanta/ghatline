extends SceneTree
## Road art rides in existing UV2 data. Verify all regions and branch exclusions.
const Cell := preload("res://cell.gd")
const Alps := preload("res://alps.gd")
var failures := PackedStringArray()
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok: failures.append(label)

func tags(cell, first: int, kind: float, left: float, right: float) -> bool:
	for i in 6:
		var data: Vector2 = cell.material_kinds[first+i]
		if data.x!=kind or not is_equal_approx(data.y,left if i in [0,1,3] else right):
			return false
	return true

func _initialize() -> void:
	for id: String in ["val_sera","lago_bruma","col_vetro"]:
		Alps.set_region(id)
		var old := Cell.new()
		var mobile := Cell.new()
		mobile.mobile_surface_detail = true
		mobile.mobile_alpine_relief = true
		for cell in [old,mobile]:
			cell.ribbon(0.,5.,-4.65,4.65,0.,Color("46494b"),false,1.0)
			cell.ribbon(0.,5.,-5.50,5.50,-0.036,Color("a29a86"),false,2.0)
			cell.ribbon(0.,3.,-0.067,0.067,0.016,Color("f8edd1"))
			cell.ribbon(0.,5.,4.11,4.25,0.016,Color("faf2d9"))
			cell.ribbon(2.,2.35,0.12,4.12,0.051,Color.WHITE)
			cell.ribbon(0.,5.,-3.50,3.50,-0.022,Color("b49971"),true,2.0)
			cell.ribbon(0.,5.,4.50,27.,-0.014,Color("817e76"),false,2.0)
		check(mobile.verts==old.verts and mobile.normals==old.normals and mobile.colors==old.colors,id+" mobile artwork preserves every road vertex, surface normal, and original tint")
		check(mobile.verts.size()==42 and old.verts.size()==42,id+" identical triangle count")
		check(tags(mobile,0,1.0,-4.65,4.65),id+" asphalt gets real lateral coordinate")
		check(tags(mobile,6,2.125,-5.5,5.5),id+" gravel apron identified independently")
		check(tags(mobile,12,10.125,-1,1) and tags(mobile,18,10.125,-1,1),id+" narrow dash and edge paint coordinates")
		check(tags(mobile,24,10.0,0,0),id+" regulatory stop bar retains high contrast")
		check(tags(mobile,30,2.0,0,0) and tags(mobile,36,2.0,0,0),id+" no shoulder texture in gravel fork or forecourt")
		check(tags(old,6,2.0,0,0) and tags(old,12,0.0,0,0),id+" desktop visual metadata unchanged")
		for side in [-1,1]:
			var cell := Cell.new()
			cell.mobile_surface_detail = true
			cell.mobile_alpine_relief = true
			cell.landscape(0,10,side)
			var seam_ok := true
			for corner in 6:
				var attr: Vector2 = cell.material_kinds[corner]
				var v: Vector3 = cell.verts[corner]
				var inner := v==cell.ground(0,side,0) or v==cell.ground(10,side,0)
				seam_ok = seam_ok and attr.x==3.125 and is_equal_approx(attr.y,(5.25 if inner else 30.0)*side)
			check(seam_ok,id+" near meadow receives signed shoulder distance after corner reordering")
			check(cell.material_kinds[6].x!=3.125,id+" no verge effect on mountains")
	var bed := Cell.new()
	bed.mobile_surface_detail = true
	bed.mobile_alpine_relief = true
	Alps.set_region("val_sera")
	bed.landscape(1040,1050,1)
	check(bed.material_kinds[0].x!=3.125,"bridge basin excluded")
	var tunnel := Cell.new()
	tunnel.mobile_surface_detail = true
	tunnel.mobile_alpine_relief = true
	tunnel.landscape(1600,1610,-1)
	check(tunnel.material_kinds[0].x!=3.125,"tunnel face excluded")
	for failure in failures: push_error(failure)
	print("GHATLINE_ANDROID_M5_ROAD: %d checks; %d failures" % [count,failures.size()])
	quit(0 if failures.is_empty() else 1)
