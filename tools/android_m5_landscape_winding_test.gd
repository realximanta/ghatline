extends SceneTree
## Cover the original cull-disabled lighting failure: Godot Compatibility
## treats anticlockwise faces as backfaces and negates their authored normal.
const A := preload("res://alps.gd")
const Cell := preload("res://cell.gd")
var count := 0
var failures := PackedStringArray()

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok: failures.append(label)

func front(cell, at: int) -> Vector3:
	return (cell.verts[at+2]-cell.verts[at]).cross(cell.verts[at+1]-cell.verts[at]).normalized()

func _initialize() -> void:
	for region: String in ["val_sera","lago_bruma","col_vetro"]:
		A.set_region(region)
		for side in [-1,1]:
			# Include normal meadow, verge near a gravel spur, bridge/tunnel
			# stations, and two cells on either side of the loop seam.
			for s in [0,200,1040,1600,3110,6990,11000,11990]:
				var label := "%s:%d/%d " % [region,s,side]
				var mobile := Cell.new()
				mobile.mobile_surface_detail = true
				mobile.mobile_alpine_relief = true
				mobile.landscape(s,s+10,side)
				var placed := true
				var lit := true
				for k in 8:
					# Unchanged quad diagonal and positions, whichever side is faced.
					var a := mobile.ground(s,side,k)
					var b := mobile.ground(s+10,side,k)
					var c := mobile.ground(s+10,side,k+1)
					var d := mobile.ground(s,side,k+1)
					var index := k*6
					var first := [mobile.verts[index+1],mobile.verts[index+2]]
					var second := [mobile.verts[index+4],mobile.verts[index+5]]
					placed = placed and mobile.verts[index]==a and mobile.verts[index+3]==a and b in first and c in first and c in second and d in second
					lit = lit and front(mobile,index).dot(mobile.normals[index]) > 0.99 and front(mobile,index+3).dot(mobile.normals[index+3]) > 0.99
				check(placed,label+"same coverage and triangle split")
				check(lit,label+"front-face normal matches diffuse lighting normal on both banks")
	# Desktop And M3 keep the same legacy ordering, even if its old
	# backface shading looked different.
	for side in [-1,1]:
		var pc := Cell.new()
		var m3 := Cell.new()
		m3.mobile_surface_detail = true
		pc.landscape(0,10,side)
		m3.landscape(0,10,side)
		check(pc.verts==m3.verts and pc.normals==m3.normals,"unchanged legacy positions")
		check(pc.verts[1]==pc.ground(10,side,0),"unchanged legacy winding")
	A.set_region("val_sera")
	for issue in failures: push_error(issue)
	print("GHATLINE_ANDROID_M5_LANDSCAPE_WINDING %d checks, %d failures" % [count,failures.size()])
	quit(0 if failures.is_empty() else 1)
